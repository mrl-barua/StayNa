import { Injectable, Logger, OnApplicationBootstrap } from '@nestjs/common';
import { Cron } from '@nestjs/schedule';
import { BillType, Prisma, TenancyStatus } from '@prisma/client';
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

  constructor(private readonly prisma: PrismaService) {}

  /** Catch-up after downtime — generation is idempotent (unique tenancy+type+period). */
  onApplicationBootstrap() {
    void this.generateRentBills().catch((error: Error) =>
      this.logger.error(`Rent bill generation failed: ${error.message}`),
    );
  }

  @Cron('0 2 * * *', { timeZone: 'Asia/Manila' })
  async generateRentBills() {
    const today = manilaToday();
    const tenancies = await this.prisma.tenancy.findMany({
      where: { status: { not: TenancyStatus.ARCHIVED } },
    });

    let created = 0;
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
        if (dueDate.getTime() - today.getTime() > GENERATE_LEAD_DAYS * DAY_MS) {
          continue;
        }
        const period = `${dueDate.getUTCFullYear()}-${String(dueDate.getUTCMonth() + 1).padStart(2, '0')}`;
        try {
          await this.prisma.bill.create({
            data: {
              tenancyId: tenancy.id,
              type: BillType.RENT,
              description: `Rent for ${MONTHS[dueDate.getUTCMonth()]} ${dueDate.getUTCFullYear()}`,
              amount: tenancy.monthlyRent,
              dueDate,
              period,
            },
          });
          created++;
        } catch (e) {
          if (
            e instanceof Prisma.PrismaClientKnownRequestError &&
            e.code === 'P2002'
          ) {
            continue; // already generated for this period
          }
          throw e;
        }
      }
    }
    if (created > 0) this.logger.log(`Generated ${created} rent bill(s)`);
  }
}
