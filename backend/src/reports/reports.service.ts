import { BadRequestException, ForbiddenException, Injectable } from '@nestjs/common';
import { PaymentStatus, Prisma, TenancyStatus, Tier } from '@prisma/client';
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
  RevenueHouseBreakdown,
  RevenueMonth,
  RevenueQueryDto,
  RevenueReport,
} from './dto/revenue.dto';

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

    // The caller's houses in scope — zero-fills months with no revenue and
    // gives the occupancy denominator its capacity.
    const houses = await this.prisma.boardingHouse.findMany({
      where: { ownerId, ...(houseId ? { id: houseId } : {}) },
      select: { id: true, name: true },
    });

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

    // Zero-filled house × month revenue grid.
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

    // Report the actual whole-month coverage, not the raw (possibly
    // mid-month) query args — the data really does include every day of
    // toMonthStart's month.
    const periodToInclusive = new Date(rangeEndExclusive.getTime() - 86_400_000);

    return {
      period: { from: ymd(fromMonthStart), to: ymd(periodToInclusive) },
      houseId: houseId ?? null,
      months,
      totals: { revenue: grandTotal.toFixed(2) },
      houses: houseBreakdown,
    };
  }
}
