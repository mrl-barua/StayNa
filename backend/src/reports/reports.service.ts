import { BadRequestException, ForbiddenException, Injectable } from '@nestjs/common';
import { ExpenseCategory, PaymentStatus, Prisma, TenancyStatus, Tier } from '@prisma/client';
import { withDerivedStatus } from '../bills/bill-status';
import { manilaToday } from '../bills/manila-date';
import { PrismaService } from '../prisma/prisma.service';
import {
  ArrearsBill,
  ArrearsReport,
  BucketKey,
  BucketTotals,
} from './dto/arrears.dto';
import {
  PNL_CATEGORY_ORDER,
  PnlHouseBreakdown,
  PnlMonth,
  PnlQueryDto,
  PnlReport,
} from './dto/pnl.dto';
import {
  RevenueHouseBreakdown,
  RevenueMonth,
  RevenueQueryDto,
  RevenueReport,
} from './dto/revenue.dto';
import { EmailSubscriptionState } from './dto/email-subscription.dto';

const ZERO = new Prisma.Decimal(0);
const ymd = (d: Date) => d.toISOString().slice(0, 10);
/** YYYY-MM for a UTC-midnight Date. */
const ym = (d: Date) =>
  `${d.getUTCFullYear()}-${String(d.getUTCMonth() + 1).padStart(2, '0')}`;
/** First of the month containing `d`, UTC. */
const monthStartOf = (d: Date) =>
  new Date(Date.UTC(d.getUTCFullYear(), d.getUTCMonth(), 1));
/** Longest range this report will bucket — 10 years — to bound the work. */
const MAX_MONTHS = 120;

interface RevenueRow {
  month: string;
  houseId: string;
  houseName: string;
  collected: string;
}

interface ExpenseRow {
  month: string;
  houseId: string;
  category: ExpenseCategory;
  total: string;
}

/** A resolved whole-month report window, shared by revenue() and pnl(). */
interface MonthRange {
  fromMonthStart: Date;
  rangeEndExclusive: Date;
  monthKeys: string[];
  /** The actual whole-month coverage reported (YYYY-MM-DD bounds). */
  period: { from: string; to: string };
}

function bucketFor(daysPastDue: number): BucketKey {
  if (daysPastDue <= 30) return 'b1_30';
  if (daysPastDue <= 60) return 'b31_60';
  if (daysPastDue <= 90) return 'b61_90';
  return 'b90';
}

/** Mutable accumulator: Decimal per bucket + Decimal total. */
class Buckets {
  b1_30 = ZERO;
  b31_60 = ZERO;
  b61_90 = ZERO;
  b90 = ZERO;
  total = ZERO;
  add(bucket: BucketKey, amount: Prisma.Decimal) {
    this[bucket] = this[bucket].plus(amount);
    this.total = this.total.plus(amount);
  }
  toJson(): { byBucket: BucketTotals; total: string } {
    return {
      byBucket: {
        b1_30: this.b1_30.toFixed(2),
        b31_60: this.b31_60.toFixed(2),
        b61_90: this.b61_90.toFixed(2),
        b90: this.b90.toFixed(2),
      },
      total: this.total.toFixed(2),
    };
  }
}

interface TenantAcc {
  tenancyId: string;
  tenantName: string | null;
  movedOut: boolean;
  buckets: Buckets;
  bills: ArrearsBill[];
}
interface HouseAcc {
  houseId: string;
  houseName: string;
  buckets: Buckets;
  tenants: Map<string, TenantAcc>;
}

@Injectable()
export class ReportsService {
  constructor(private readonly prisma: PrismaService) {}

  /** Current monthly-report-email opt-in state for this owner. */
  async getEmailSubscription(ownerId: string): Promise<EmailSubscriptionState> {
    const owner = await this.prisma.user.findUniqueOrThrow({
      where: { id: ownerId },
      select: { monthlyReportEmails: true },
    });
    return { enabled: owner.monthlyReportEmails };
  }

  /**
   * Opt in/out of the monthly emailed report exports (MonthlyReportEmailCron
   * sends prior-month revenue + current arrears XLSX on the 1st of each
   * month). Available regardless of tier — unlike arrears()/revenue() there
   * is no PRO gate here, so a non-Pro owner may flip this on, but the cron
   * applies the same gate before actually emailing, so nothing is sent until
   * they qualify.
   */
  async setEmailSubscription(
    ownerId: string,
    enabled: boolean,
  ): Promise<EmailSubscriptionState> {
    const owner = await this.prisma.user.update({
      where: { id: ownerId },
      data: { monthlyReportEmails: enabled },
      select: { monthlyReportEmails: true },
    });
    return { enabled: owner.monthlyReportEmails };
  }

  /**
   * Owner collections worklist: overdue debt by house → tenant → bills, aged.
   * PRO-gated. Optional `houseId` narrows to one house — scoped like
   * OwnerBillsQueryDto.houseId, so a foreign id just matches nothing.
   */
  async arrears(ownerId: string, houseId?: string): Promise<ArrearsReport> {
    const owner = await this.prisma.user.findUniqueOrThrow({
      where: { id: ownerId },
      select: { tier: true },
    });
    if (owner.tier !== Tier.PRO) {
      throw new ForbiddenException(
        'Reports are a Pro feature. Upgrade to Pro to see your arrears report.',
      );
    }

    const today = manilaToday();
    // No tenancy.status filter — moved-out debtors must appear.
    const bills = await this.prisma.bill.findMany({
      where: {
        voidedAt: null,
        tenancy: {
          room: { ...(houseId ? { houseId } : {}), house: { ownerId } },
        },
      },
      select: {
        id: true,
        type: true,
        amount: true,
        dueDate: true,
        payments: { select: { amount: true, status: true } },
        tenancy: {
          select: {
            id: true,
            status: true,
            tenantName: true,
            graceDays: true,
            user: { select: { name: true } },
            room: { select: { house: { select: { id: true, name: true } } } },
          },
        },
      },
    });

    const houses = new Map<string, HouseAcc>();
    const grand = new Buckets();

    for (const bill of bills) {
      const derived = withDerivedStatus(bill, today, bill.tenancy?.graceDays);
      const remaining = bill.amount.minus(derived.approvedTotal);
      if (derived.status !== 'OVERDUE' || !remaining.gt(0)) continue;

      const daysPastDue = Math.floor(
        (today.getTime() - bill.dueDate.getTime()) / 86_400_000,
      );
      const bucket = bucketFor(daysPastDue);

      const h = bill.tenancy.room.house;
      let houseAcc = houses.get(h.id);
      if (!houseAcc) {
        houseAcc = {
          houseId: h.id,
          houseName: h.name,
          buckets: new Buckets(),
          tenants: new Map(),
        };
        houses.set(h.id, houseAcc);
      }
      const tn = bill.tenancy;
      let tenantAcc = houseAcc.tenants.get(tn.id);
      if (!tenantAcc) {
        tenantAcc = {
          tenancyId: tn.id,
          // Unregistered tenants have no user row — fall back to the name the
          // owner entered on the tenancy so the worklist never shows a blank.
          tenantName: tn.user?.name ?? tn.tenantName ?? null,
          movedOut: tn.status === TenancyStatus.ARCHIVED,
          buckets: new Buckets(),
          bills: [],
        };
        houseAcc.tenants.set(tn.id, tenantAcc);
      }

      tenantAcc.bills.push({
        billId: bill.id,
        type: bill.type,
        dueDate: bill.dueDate.toISOString(),
        daysPastDue,
        bucket,
        remaining: remaining.toFixed(2),
      });
      tenantAcc.buckets.add(bucket, remaining);
      houseAcc.buckets.add(bucket, remaining);
      grand.add(bucket, remaining);
    }

    // Sort: houses by total desc → tenants by total desc → bills oldest-first.
    const houseList = [...houses.values()]
      .sort((a, b) => b.buckets.total.cmp(a.buckets.total))
      .map((h) => ({
        houseId: h.houseId,
        houseName: h.houseName,
        totals: h.buckets.toJson(),
        tenants: [...h.tenants.values()]
          .sort((a, b) => b.buckets.total.cmp(a.buckets.total))
          .map((t) => ({
            tenancyId: t.tenancyId,
            tenantName: t.tenantName,
            movedOut: t.movedOut,
            totals: t.buckets.toJson(),
            bills: t.bills.sort((a, b) => b.daysPastDue - a.daysPastDue),
          })),
      }));

    return { totals: grand.toJson(), houses: houseList };
  }

  /**
   * Owner revenue report: accepted-payment revenue bucketed by Manila month,
   * plus an occupancy-% trend, over an arbitrary (whole-month) range. PRO-gated
   * like arrears. `houseId` scopes to one house (foreign ids match nothing,
   * per OwnerBillsQueryDto convention); `houses` is always populated here —
   * ReportsController strips it from the plain JSON route when `houseId` is
   * set, but CSV/XLSX exports always render the breakdown.
   *
   * Revenue is one GROUP BY query (mirrors DashboardService's revenue
   * rollup); occupancy is derived from a bounded per-owner fetch of room
   * capacities and tenancy move-in/out dates, overlapped against each month
   * in JS — bounded by the owner's own data, not a whole-table scan.
   * Occupancy's denominator uses each room's *current* capacity/archival
   * state for every month in range (like DashboardService.getSummary), so it
   * is an approximation for months before a room was added/archived.
   */
  async revenue(ownerId: string, query: RevenueQueryDto): Promise<RevenueReport> {
    const owner = await this.prisma.user.findUniqueOrThrow({
      where: { id: ownerId },
      select: { tier: true },
    });
    if (owner.tier !== Tier.PRO) {
      throw new ForbiddenException(
        'Reports are a Pro feature. Upgrade to Pro to see your revenue report.',
      );
    }

    const { houseId } = query;
    const range = this.resolveMonthRange(query);
    const { fromMonthStart, rangeEndExclusive, monthKeys } = range;

    // The caller's houses in scope — zero-fills months with no revenue and
    // gives the occupancy denominator its capacity.
    const houses = await this.prisma.boardingHouse.findMany({
      where: { ownerId, ...(houseId ? { id: houseId } : {}) },
      select: { id: true, name: true },
    });

    const perHouseMonth = await this.revenueByHouseMonth(
      ownerId,
      houseId,
      houses,
      fromMonthStart,
      rangeEndExclusive,
      monthKeys,
    );

    // Occupancy inputs: bounded to the owner's (optionally one house's) rooms
    // and tenancies — not a whole-table scan.
    const houseScope = { ownerId, ...(houseId ? { id: houseId } : {}) };
    const [rooms, tenancies] = await Promise.all([
      this.prisma.room.findMany({
        where: { archivedAt: null, house: houseScope },
        select: { capacity: true },
      }),
      this.prisma.tenancy.findMany({
        where: { room: { house: houseScope } },
        select: { moveIn: true, moveOut: true },
      }),
    ]);
    const totalCapacity = rooms.reduce((sum, r) => sum + r.capacity, 0);

    const months: RevenueMonth[] = monthKeys.map((mk) => {
      const [y, m] = mk.split('-').map(Number);
      const monthStart = new Date(Date.UTC(y, m - 1, 1));
      const monthEnd = new Date(Date.UTC(y, m, 1)); // exclusive
      const occupied = tenancies.filter(
        (t) => t.moveIn < monthEnd && (t.moveOut == null || t.moveOut >= monthStart),
      ).length;
      const occupancyRate =
        totalCapacity > 0 ? Number((occupied / totalCapacity).toFixed(4)) : 0;

      let monthTotal = ZERO;
      for (const h of houses) monthTotal = monthTotal.plus(perHouseMonth.get(h.id)!.get(mk)!);

      return { month: mk, revenue: monthTotal.toFixed(2), occupancyRate };
    });

    const grandTotal = months.reduce(
      (sum, m) => sum.plus(m.revenue),
      ZERO,
    );

    const houseBreakdown: RevenueHouseBreakdown[] = houses.map((h) => {
      const byMonth = perHouseMonth.get(h.id)!;
      let total = ZERO;
      const monthsOut = monthKeys.map((mk) => {
        const revenue = byMonth.get(mk)!;
        total = total.plus(revenue);
        return { month: mk, revenue: revenue.toFixed(2) };
      });
      return {
        houseId: h.id,
        houseName: h.name,
        months: monthsOut,
        total: total.toFixed(2),
      };
    });

    return {
      period: range.period,
      houseId: houseId ?? null,
      months,
      totals: { revenue: grandTotal.toFixed(2) },
      houses: houseBreakdown,
    };
  }

  /**
   * Resolve an owner report's whole-month window from optional plain
   * YYYY-MM-DD `from`/`to` (defaulting to a trailing-12-month window ending
   * today) — the date-parsing half of revenue()'s original logic, shared
   * with pnl(). Throws on `from` after `to` or a range spanning more than
   * MAX_MONTHS.
   */
  private resolveMonthRange(query: { from?: string; to?: string }): MonthRange {
    const today = manilaToday();
    const toDate = query.to ? new Date(`${query.to}T00:00:00.000Z`) : today;
    const toMonthStart = monthStartOf(toDate);
    const fromDate = query.from
      ? new Date(`${query.from}T00:00:00.000Z`)
      : new Date(
          Date.UTC(toMonthStart.getUTCFullYear(), toMonthStart.getUTCMonth() - 11, 1),
        );
    const fromMonthStart = monthStartOf(fromDate);
    if (fromMonthStart > toMonthStart) {
      throw new BadRequestException('`from` must be on or before `to`.');
    }
    // Exclusive upper bound: first of the month after `to`'s month.
    const rangeEndExclusive = new Date(
      Date.UTC(toMonthStart.getUTCFullYear(), toMonthStart.getUTCMonth() + 1, 1),
    );

    const monthKeys: string[] = [];
    for (
      let d = fromMonthStart;
      d < rangeEndExclusive;
      d = new Date(Date.UTC(d.getUTCFullYear(), d.getUTCMonth() + 1, 1))
    ) {
      monthKeys.push(ym(d));
      if (monthKeys.length > MAX_MONTHS) {
        throw new BadRequestException(
          `Date range too large — max ${MAX_MONTHS} months.`,
        );
      }
    }

    // Report the actual whole-month coverage, not the raw (possibly
    // mid-month) query args — the data really does include every day of
    // toMonthStart's month.
    const periodToInclusive = new Date(rangeEndExclusive.getTime() - 86_400_000);

    return {
      fromMonthStart,
      rangeEndExclusive,
      monthKeys,
      period: { from: ymd(fromMonthStart), to: ymd(periodToInclusive) },
    };
  }

  /**
   * Zero-filled house × month accepted-payment revenue grid — the exact
   * rollup revenue() has always used, extracted so pnl() can reuse it
   * verbatim rather than re-deriving "revenue" a second way.
   */
  private async revenueByHouseMonth(
    ownerId: string,
    houseId: string | undefined,
    houses: { id: string }[],
    fromMonthStart: Date,
    rangeEndExclusive: Date,
    monthKeys: string[],
  ): Promise<Map<string, Map<string, Prisma.Decimal>>> {
    const houseFilter = houseId ? Prisma.sql`AND h."id" = ${houseId}` : Prisma.empty;
    const revenueRows = await this.prisma.$queryRaw<RevenueRow[]>(Prisma.sql`
      SELECT to_char(p."decidedAt", 'YYYY-MM') AS "month",
             h."id"                            AS "houseId",
             h."name"                          AS "houseName",
             SUM(p."amount")::text             AS "collected"
      FROM "PaymentSubmission" p
      JOIN "Bill" b          ON b."id" = p."billId"
      JOIN "Tenancy" t       ON t."id" = b."tenancyId"
      JOIN "Room" r          ON r."id" = t."roomId"
      JOIN "BoardingHouse" h ON h."id" = r."houseId"
      WHERE p."status" = ${PaymentStatus.ACCEPTED}::"PaymentStatus"
        AND p."decidedAt" >= ${fromMonthStart}
        AND p."decidedAt" <  ${rangeEndExclusive}
        AND b."voidedAt" IS NULL
        AND h."ownerId" = ${ownerId}
        ${houseFilter}
      GROUP BY 1, 2, 3
    `);

    const perHouseMonth = new Map<string, Map<string, Prisma.Decimal>>();
    for (const h of houses) {
      perHouseMonth.set(h.id, new Map(monthKeys.map((mk) => [mk, ZERO])));
    }
    for (const row of revenueRows) {
      const months = perHouseMonth.get(row.houseId);
      if (months?.has(row.month)) {
        months.set(row.month, new Prisma.Decimal(row.collected));
      }
    }
    return perHouseMonth;
  }

  /**
   * Zero-filled house × month × category expense grid (mirrors
   * revenueByHouseMonth's shape) — every PNL_CATEGORY_ORDER entry is always
   * present per house × month, even at zero, so pnl()'s category breakdown
   * never has to special-case a missing category.
   */
  private async expensesByHouseMonthCategory(
    ownerId: string,
    houseId: string | undefined,
    houses: { id: string }[],
    fromMonthStart: Date,
    rangeEndExclusive: Date,
    monthKeys: string[],
  ): Promise<Map<string, Map<string, Map<ExpenseCategory, Prisma.Decimal>>>> {
    const houseFilter = houseId ? Prisma.sql`AND h."id" = ${houseId}` : Prisma.empty;
    const rows = await this.prisma.$queryRaw<ExpenseRow[]>(Prisma.sql`
      SELECT to_char(e."incurredOn", 'YYYY-MM') AS "month",
             e."houseId"                        AS "houseId",
             e."category"::text                 AS "category",
             SUM(e."amount")::text              AS "total"
      FROM "Expense" e
      JOIN "BoardingHouse" h ON h."id" = e."houseId"
      WHERE e."incurredOn" >= ${fromMonthStart}
        AND e."incurredOn" <  ${rangeEndExclusive}
        AND h."ownerId" = ${ownerId}
        ${houseFilter}
      GROUP BY 1, 2, 3
    `);

    const grid = new Map<string, Map<string, Map<ExpenseCategory, Prisma.Decimal>>>();
    for (const h of houses) {
      grid.set(
        h.id,
        new Map(
          monthKeys.map((mk) => [
            mk,
            new Map(PNL_CATEGORY_ORDER.map((c) => [c, ZERO])),
          ]),
        ),
      );
    }
    for (const row of rows) {
      const categories = grid.get(row.houseId)?.get(row.month);
      if (categories?.has(row.category)) {
        categories.set(row.category, new Prisma.Decimal(row.total));
      }
    }
    return grid;
  }

  /**
   * Owner P&L report: monthly revenue - expenses = net, per house, over an
   * arbitrary (whole-month) range. PRO-gated and shaped like revenue()
   * (`houseId` scopes to one house; `houses` is always populated here —
   * ReportsController strips it from the plain JSON route when `houseId` is
   * set, like revenue's). Revenue reuses revenueByHouseMonth() — the exact
   * rollup the revenue report uses — so the two reports can never disagree
   * on what counts as revenue; expenses come from a second, analogous
   * house × month × category rollup.
   */
  async pnl(ownerId: string, query: PnlQueryDto): Promise<PnlReport> {
    const owner = await this.prisma.user.findUniqueOrThrow({
      where: { id: ownerId },
      select: { tier: true },
    });
    if (owner.tier !== Tier.PRO) {
      throw new ForbiddenException(
        'Reports are a Pro feature. Upgrade to Pro to see your profit & loss report.',
      );
    }

    const { houseId } = query;
    const range = this.resolveMonthRange(query);
    const { fromMonthStart, rangeEndExclusive, monthKeys } = range;

    const houses = await this.prisma.boardingHouse.findMany({
      where: { ownerId, ...(houseId ? { id: houseId } : {}) },
      select: { id: true, name: true },
    });

    const [revenueGrid, expenseGrid] = await Promise.all([
      this.revenueByHouseMonth(
        ownerId,
        houseId,
        houses,
        fromMonthStart,
        rangeEndExclusive,
        monthKeys,
      ),
      this.expensesByHouseMonthCategory(
        ownerId,
        houseId,
        houses,
        fromMonthStart,
        rangeEndExclusive,
        monthKeys,
      ),
    ]);

    const monthPnl = (houseIds: string[], mk: string): PnlMonth => {
      let revenue = ZERO;
      let expenses = ZERO;
      const byCategory = new Map<ExpenseCategory, Prisma.Decimal>(
        PNL_CATEGORY_ORDER.map((c) => [c, ZERO]),
      );
      for (const hId of houseIds) {
        revenue = revenue.plus(revenueGrid.get(hId)!.get(mk)!);
        const categories = expenseGrid.get(hId)!.get(mk)!;
        for (const c of PNL_CATEGORY_ORDER) {
          const amount = categories.get(c)!;
          expenses = expenses.plus(amount);
          byCategory.set(c, byCategory.get(c)!.plus(amount));
        }
      }
      return {
        month: mk,
        revenue: revenue.toFixed(2),
        expenses: expenses.toFixed(2),
        net: revenue.minus(expenses).toFixed(2),
        expensesByCategory: PNL_CATEGORY_ORDER.map((c) => ({
          category: c,
          amount: byCategory.get(c)!.toFixed(2),
        })),
      };
    };

    const sumField = (
      list: PnlMonth[],
      field: 'revenue' | 'expenses' | 'net',
    ): string => list.reduce((sum, m) => sum.plus(m[field]), ZERO).toFixed(2);

    const allHouseIds = houses.map((h) => h.id);
    const months: PnlMonth[] = monthKeys.map((mk) => monthPnl(allHouseIds, mk));

    const houseBreakdown: PnlHouseBreakdown[] = houses.map((h) => {
      const houseMonths = monthKeys.map((mk) => monthPnl([h.id], mk));
      return {
        houseId: h.id,
        houseName: h.name,
        months: houseMonths,
        totals: {
          revenue: sumField(houseMonths, 'revenue'),
          expenses: sumField(houseMonths, 'expenses'),
          net: sumField(houseMonths, 'net'),
        },
      };
    });

    return {
      period: range.period,
      houseId: houseId ?? null,
      months,
      totals: {
        revenue: sumField(months, 'revenue'),
        expenses: sumField(months, 'expenses'),
        net: sumField(months, 'net'),
      },
      houses: houseBreakdown,
    };
  }
}
