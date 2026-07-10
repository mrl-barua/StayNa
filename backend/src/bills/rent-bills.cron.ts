import { Injectable, Logger, OnApplicationBootstrap } from '@nestjs/common';
import { Cron } from '@nestjs/schedule';
import { Bill, BillType, Prisma, TenancyStatus } from '@prisma/client';
import { withCronLock } from '../common/cron-lock';
import { NotificationType } from '../notifications/notification-types';
import { NotificationsService } from '../notifications/notifications.service';
import { PrismaService } from '../prisma/prisma.service';
import { manilaToday } from './manila-date';

/** Bills appear this many days before their due date. */
const GENERATE_LEAD_DAYS = 7;
const DAY_MS = 24 * 60 * 60 * 1000;

const MONTHS = [
  'January',
  'February',
  'March',
  'April',
  'May',
  'June',
  'July',
  'August',
  'September',
  'October',
  'November',
  'December',
];

@Injectable()
export class RentBillsCron implements OnApplicationBootstrap {
  private readonly logger = new Logger(RentBillsCron.name);

  constructor(
    private readonly prisma: PrismaService,
    private readonly notifications: NotificationsService,
  ) {}

  /** Catch-up after downtime — generation is idempotent (one bill ever per tenancy+type+period). */
  onApplicationBootstrap() {
    void this.generateRentBills().catch((error: Error) =>
      this.logger.error(`Rent bill generation failed: ${error.message}`),
    );
  }

  /**
   * Creates a bill, or returns null if one already exists for this period —
   * including a VOIDED one. Voiding a RENT/GUEST bill means "waive this
   * period", so the pre-check deliberately ignores `voidedAt`: the partial
   * unique index only covers live rows (it exists so an owner can hand-issue a
   * corrected bill on a voided period) and would otherwise let the cron
   * silently resurrect and re-notify the waived bill. The index + P2002 catch
   * stay as the backstop against concurrent runs racing the pre-check.
   */
  private async createBillIfAbsent(
    data: Prisma.BillUncheckedCreateInput & { period: string },
  ): Promise<Bill | null> {
    const existing = await this.prisma.bill.findFirst({
      where: {
        tenancyId: data.tenancyId,
        type: data.type,
        period: data.period,
      },
      select: { id: true },
    });
    if (existing) return null; // already billed (live or voided/waived)
    try {
      return await this.prisma.bill.create({ data });
    } catch (e) {
      if (
        e instanceof Prisma.PrismaClientKnownRequestError &&
        e.code === 'P2002'
      ) {
        return null; // lost a race with a concurrent run for this period
      }
      throw e;
    }
  }

  /** Tell the tenant a freshly-generated bill is waiting (no-op if unregistered). */
  private async notifyNewBill(userId: string | null, bill: Bill) {
    if (!userId) return;
    await this.notifications.create({
      userId,
      type: NotificationType.BILL_NEW,
      title: 'New bill',
      body: `${bill.description}: ₱${bill.amount.toString()}`,
      payload: { billId: bill.id },
    });
  }

  // Advisory-locked: with several API instances exactly one runs, the rest skip.
  @Cron('0 2 * * *', { timeZone: 'Asia/Manila' })
  async generateRentBills() {
    await withCronLock(this.prisma, 'rent-bills', () => this.runGeneration());
  }

  private async runGeneration() {
    const today = manilaToday();
    const tenancies = await this.prisma.tenancy.findMany({
      where: { status: { not: TenancyStatus.ARCHIVED } },
      include: { guests: { where: { removedAt: null } } },
    });

    let rentCreated = 0;
    let guestCreated = 0;

    for (const tenancy of tenancies) {
      // This month's bill, plus next month's once inside the lead window
      // (covers due days early in the month, e.g. due Jul 3 appears Jun 26).
      for (const monthOffset of [0, 1]) {
        const dueDate = new Date(
          Date.UTC(
            today.getUTCFullYear(),
            today.getUTCMonth() + monthOffset,
            tenancy.dueDay, // capped at 28, so no month-length issues
          ),
        );
        if (dueDate < tenancy.moveIn) continue;
        // A set moveOut means the tenant is gone by then: never bill a period
        // that falls due after it. Belt-and-braces with the ARCHIVED filter
        // above (archive() sets both) — this also covers any future flow that
        // records a move-out without archiving.
        if (tenancy.moveOut && tenancy.moveOut < dueDate) continue;
        if (dueDate.getTime() - today.getTime() > GENERATE_LEAD_DAYS * DAY_MS) {
          continue;
        }
        const period = `${dueDate.getUTCFullYear()}-${String(dueDate.getUTCMonth() + 1).padStart(2, '0')}`;
        const label = `${MONTHS[dueDate.getUTCMonth()]} ${dueDate.getUTCFullYear()}`;

        // RENT bill — independent dedup
        const rentBill = await this.createBillIfAbsent({
          tenancyId: tenancy.id,
          type: BillType.RENT,
          description: `Rent for ${label}`,
          amount: tenancy.monthlyRent,
          dueDate,
          period,
        });
        if (rentBill) {
          rentCreated++;
          await this.notifyNewBill(tenancy.userId, rentBill);
        }

        // GUEST bill — only when there are active guests with a non-zero total fee
        if (tenancy.guests.length > 0) {
          const amount = tenancy.guests.reduce(
            (sum, g) => sum.plus(g.feeAmount),
            new Prisma.Decimal(0),
          );
          if (amount.greaterThan(0)) {
            const guestBill = await this.createBillIfAbsent({
              tenancyId: tenancy.id,
              type: BillType.GUEST,
              description: `Guest fee for ${label} (${tenancy.guests.map((g) => g.name).join(', ')})`,
              amount,
              dueDate,
              period,
            });
            if (guestBill) {
              guestCreated++;
              await this.notifyNewBill(tenancy.userId, guestBill);
            }
          }
        }
      }
    }

    if (rentCreated > 0 || guestCreated > 0) {
      this.logger.log(
        `Generated ${rentCreated} rent + ${guestCreated} guest bill(s)`,
      );
    }
  }
}
