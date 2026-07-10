import { Injectable, Logger, OnApplicationBootstrap } from '@nestjs/common';
import { Cron } from '@nestjs/schedule';
import {
  Bill,
  BillType,
  Prisma,
  Tenancy,
  TenancyStatus,
} from '@prisma/client';
import { withCronLock } from '../common/cron-lock';
import { NotificationType } from '../notifications/notification-types';
import { NotificationsService } from '../notifications/notifications.service';
import { PrismaService } from '../prisma/prisma.service';
import { manilaToday } from './manila-date';

/** Bills appear this many days before their due date (matches the rent cron). */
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

/**
 * Monthly generation for recurring non-rent charges (BillTemplate). Mirrors
 * RentBillsCron: Manila-calendar due dates, a 7-day lead window over this and
 * next month, advisory-locked so one API instance runs, and idempotent via a
 * (tenancy, template, period) dedup that treats a voided bill as "waived for
 * this period" — never resurrected.
 */
@Injectable()
export class TemplateBillsCron implements OnApplicationBootstrap {
  private readonly logger = new Logger(TemplateBillsCron.name);

  constructor(
    private readonly prisma: PrismaService,
    private readonly notifications: NotificationsService,
  ) {}

  /** Catch-up after downtime — generation is idempotent (one bill ever per tenancy+template+period). */
  onApplicationBootstrap() {
    void this.generateTemplateBills().catch((error: Error) =>
      this.logger.error(`Template bill generation failed: ${error.message}`),
    );
  }

  /**
   * Creates a bill, or returns null if one already exists for this
   * tenancy+template+period — including a VOIDED one. Voiding a template bill
   * means "waive this period" (same semantics as RENT/GUEST), so the pre-check
   * deliberately ignores `voidedAt`: the partial unique index only covers live
   * rows (so an owner can hand-issue a corrected bill on a voided period) and
   * would otherwise let the cron silently resurrect and re-notify the waived
   * bill. The index + P2002 catch stay as the backstop against concurrent runs
   * racing the pre-check.
   */
  private async createBillIfAbsent(
    data: Prisma.BillUncheckedCreateInput & {
      period: string;
      templateId: string;
    },
  ): Promise<Bill | null> {
    const existing = await this.prisma.bill.findFirst({
      where: {
        tenancyId: data.tenancyId,
        templateId: data.templateId,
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

  // Advisory-locked: with several API instances exactly one runs, the rest
  // skip. Staggered 30 minutes after the rent cron so the two never contend.
  @Cron('30 2 * * *', { timeZone: 'Asia/Manila' })
  async generateTemplateBills() {
    await withCronLock(this.prisma, 'template-bills', () =>
      this.runGeneration(),
    );
  }

  private async runGeneration() {
    const today = manilaToday();
    // Inactive templates and archived houses drop out at the query: a template
    // on an archived house is dormant, not deleted (unarchive resumes it).
    const templates = await this.prisma.billTemplate.findMany({
      where: { active: true, house: { archivedAt: null } },
      orderBy: { createdAt: 'asc' },
    });
    if (templates.length === 0) return;

    // One tenancy fetch per house — templates in the same house share the
    // fan-out set. Only ACTIVE tenancies are billed (INVITED hasn't moved in
    // for utility purposes; ARCHIVED is moved out).
    const houseIds = [...new Set(templates.map((t) => t.houseId))];
    const tenanciesByHouse = new Map<string, Tenancy[]>();
    for (const houseId of houseIds) {
      tenanciesByHouse.set(
        houseId,
        await this.prisma.tenancy.findMany({
          where: { status: TenancyStatus.ACTIVE, room: { houseId } },
        }),
      );
    }

    let created = 0;

    for (const template of templates) {
      const houseTenancies = tenanciesByHouse.get(template.houseId) ?? [];
      // Tenancy-scoped template bills exactly that tenancy (and silently goes
      // dormant once it archives — the ACTIVE fetch above no longer returns it).
      const targets = template.tenancyId
        ? houseTenancies.filter((t) => t.id === template.tenancyId)
        : houseTenancies;

      for (const tenancy of targets) {
        // This month's bill, plus next month's once inside the lead window —
        // identical windowing to the rent cron.
        for (const monthOffset of [0, 1]) {
          const dueDate = new Date(
            Date.UTC(
              today.getUTCFullYear(),
              today.getUTCMonth() + monthOffset,
              template.dueDay, // capped at 28, so no month-length issues
            ),
          );
          if (dueDate < tenancy.moveIn) continue;
          // Never bill a period falling due after a recorded move-out.
          if (tenancy.moveOut && tenancy.moveOut < dueDate) continue;
          if (
            dueDate.getTime() - today.getTime() >
            GENERATE_LEAD_DAYS * DAY_MS
          ) {
            continue;
          }
          const period = `${dueDate.getUTCFullYear()}-${String(dueDate.getUTCMonth() + 1).padStart(2, '0')}`;
          const label = `${MONTHS[dueDate.getUTCMonth()]} ${dueDate.getUTCFullYear()}`;

          const bill = await this.createBillIfAbsent({
            tenancyId: tenancy.id,
            templateId: template.id,
            type: BillType.EXTRA,
            description: `${template.description} for ${label}`,
            amount: template.amount,
            dueDate,
            period,
          });
          if (bill) {
            created++;
            await this.notifyNewBill(tenancy.userId, bill);
          }
        }
      }
    }

    if (created > 0) {
      this.logger.log(`Generated ${created} template bill(s)`);
    }
  }
}
