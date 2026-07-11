import { ForbiddenException, Injectable } from '@nestjs/common';
import {
  PaymentStatus,
  Prisma,
  TenancyStatus,
  TicketStatus,
  Tier,
} from '@prisma/client';
import { PrismaService } from '../prisma/prisma.service';
import { manilaToday } from '../bills/manila-date';
import { DashboardSummary } from './dto/dashboard.dto';

const ZERO = new Prisma.Decimal(0);
const ymd = (d: Date) => d.toISOString().slice(0, 10);
const ym = (d: Date) =>
  `${d.getUTCFullYear()}-${String(d.getUTCMonth() + 1).padStart(2, '0')}`;

/** SUM(...)::text rows from the revenue-by-month rollup. */
interface MonthRow {
  month: string;
  collected: string;
}

/** Single-row rollup of every non-voided bill's remaining balance. */
interface BillTotalsRow {
  outstanding: string;
  overdueCount: number;
  overdueTotal: string;
}

@Injectable()
export class DashboardService {
  constructor(private readonly prisma: PrismaService) {}

  /**
   * Owner-wide metrics for the Pro dashboard: revenue (collected, outstanding,
   * 6-month trend), the payment-review queue, overdue bills, occupancy, active
   * tenants, and open tickets. Every query is scoped to the owner's houses and
   * the heavy rollups run in SQL (`GROUP BY`/`aggregate`) instead of loading
   * whole tables — money math stays in numeric/Decimal end to end. Gated on
   * the owner's PRO tier.
   */
  async getSummary(ownerId: string): Promise<DashboardSummary> {
    const owner = await this.prisma.user.findUniqueOrThrow({
      where: { id: ownerId },
      select: { tier: true },
    });
    // Pro gate (mirrors statements.service): the dashboard is a Pro feature.
    if (owner.tier !== Tier.PRO) {
      throw new ForbiddenException(
        'The dashboard is a Pro feature. Upgrade to Pro to see your analytics.',
      );
    }

    const today = manilaToday();
    const y = today.getUTCFullYear();
    const m = today.getUTCMonth();
    const monthStart = new Date(Date.UTC(y, m, 1));
    const nextMonthStart = new Date(Date.UTC(y, m + 1, 1));
    const seriesStart = new Date(Date.UTC(y, m - 5, 1)); // first of the 6th-oldest month

    // Owner scope for payment queries (payment → bill → tenancy → room → house).
    const ownerBillScope = {
      voidedAt: null,
      tenancy: { room: { house: { ownerId } } },
    };

    // --- Revenue: accepted payments across the trailing 6 months, bucketed
    // by calendar month in SQL. `decidedAt` is stored as naive UTC, so
    // to_char() yields the same YYYY-MM key the old UTC-getter code produced.
    const revenueRows = await this.prisma.$queryRaw<MonthRow[]>`
      SELECT to_char(p."decidedAt", 'YYYY-MM')       AS "month",
             SUM(p."amount")::text                   AS "collected"
      FROM "PaymentSubmission" p
      JOIN "Bill" b          ON b."id" = p."billId"
      JOIN "Tenancy" t       ON t."id" = b."tenancyId"
      JOIN "Room" r          ON r."id" = t."roomId"
      JOIN "BoardingHouse" h ON h."id" = r."houseId"
      WHERE p."status" = ${PaymentStatus.ACCEPTED}::"PaymentStatus"
        AND p."decidedAt" >= ${seriesStart}
        AND p."decidedAt" <  ${nextMonthStart}
        AND b."voidedAt" IS NULL
        AND h."ownerId" = ${ownerId}
      GROUP BY 1
    `;

    // Zero-filled month buckets, oldest → newest.
    const buckets = new Map<string, Prisma.Decimal>();
    for (let i = 0; i < 6; i++) {
      buckets.set(ym(new Date(Date.UTC(y, m - 5 + i, 1))), ZERO);
    }
    for (const row of revenueRows) {
      if (buckets.has(row.month)) {
        buckets.set(row.month, new Prisma.Decimal(row.collected));
      }
    }
    const series = [...buckets.entries()].map(([month, collected]) => ({
      month,
      collected: collected.toFixed(2),
    }));
    // The range filter caps at nextMonthStart, so "decidedAt >= monthStart"
    // is exactly the newest bucket.
    const collectedThisMonth = buckets.get(ym(monthStart)) ?? ZERO;

    // --- Outstanding & overdue: per-bill remaining = amount − accepted
    // payments, rolled up in one pass over non-archived tenancies. Mirrors
    // bill-status.ts: OVERDUE ⇔ not fully paid AND today > dueDate + graceDays
    // (graceDays is the tenancy's payment-terms grace period; date + integer
    // is a plain day-shift in Postgres, so this stays a simple date compare).
    const billTotalsRows = await this.prisma.$queryRaw<BillTotalsRow[]>`
      SELECT
        COALESCE(SUM(x."remaining") FILTER (WHERE x."remaining" > 0), 0)::text
          AS "outstanding",
        COUNT(*) FILTER (
          WHERE x."remaining" > 0
            AND x."dueDate" + x."graceDays" < ${today}
        )::int AS "overdueCount",
        COALESCE(SUM(x."remaining") FILTER (
          WHERE x."remaining" > 0
            AND x."dueDate" + x."graceDays" < ${today}
        ), 0)::text AS "overdueTotal"
      FROM (
        SELECT b."amount" - COALESCE(
                 SUM(p."amount")
                   FILTER (WHERE p."status" = ${PaymentStatus.ACCEPTED}::"PaymentStatus"),
                 0) AS "remaining",
               b."dueDate",
               t."graceDays"
        FROM "Bill" b
        JOIN "Tenancy" t       ON t."id" = b."tenancyId"
        JOIN "Room" r          ON r."id" = t."roomId"
        JOIN "BoardingHouse" h ON h."id" = r."houseId"
        LEFT JOIN "PaymentSubmission" p ON p."billId" = b."id"
        WHERE b."voidedAt" IS NULL
          AND t."status" <> ${TenancyStatus.ARCHIVED}::"TenancyStatus"
          AND h."ownerId" = ${ownerId}
        GROUP BY b."id", t."graceDays"
      ) x
    `;
    const billTotals: BillTotalsRow = billTotalsRows[0] ?? {
      outstanding: '0',
      overdueCount: 0,
      overdueTotal: '0',
    };

    // --- Pending review queue, occupancy, tenant/ticket counts: independent
    // aggregates, fired in parallel. Occupancy mirrors room-occupancy.ts —
    // occupants = non-archived tenancies + their active guests.
    const occupiedRoomScope = { archivedAt: null, house: { ownerId } };
    const [
      pending,
      capacityAgg,
      occupyingTenancies,
      activeGuests,
      activeTenants,
      openTickets,
    ] = await Promise.all([
      this.prisma.paymentSubmission.aggregate({
        where: { status: PaymentStatus.PENDING, bill: ownerBillScope },
        _count: true,
        _sum: { amount: true },
      }),
      this.prisma.room.aggregate({
        where: occupiedRoomScope,
        _sum: { capacity: true },
      }),
      this.prisma.tenancy.count({
        where: {
          status: { not: TenancyStatus.ARCHIVED },
          room: occupiedRoomScope,
        },
      }),
      this.prisma.guest.count({
        where: {
          removedAt: null,
          tenancy: {
            status: { not: TenancyStatus.ARCHIVED },
            room: occupiedRoomScope,
          },
        },
      }),
      this.prisma.tenancy.count({
        where: { status: TenancyStatus.ACTIVE, room: { house: { ownerId } } },
      }),
      this.prisma.ticket.count({
        where: {
          status: { in: [TicketStatus.OPEN, TicketStatus.IN_PROGRESS] },
          tenancy: { room: { house: { ownerId } } },
        },
      }),
    ]);

    const capacity = capacityAgg._sum.capacity ?? 0;
    const occupied = occupyingTenancies + activeGuests;
    const rate = capacity > 0 ? Number((occupied / capacity).toFixed(4)) : 0;

    return {
      period: { from: ymd(monthStart), to: ymd(today) },
      revenue: {
        collectedThisMonth: collectedThisMonth.toFixed(2),
        outstanding: new Prisma.Decimal(billTotals.outstanding).toFixed(2),
        series,
      },
      pendingPayments: {
        count: pending._count,
        total: (pending._sum.amount ?? ZERO).toFixed(2),
      },
      overdueBills: {
        count: billTotals.overdueCount,
        total: new Prisma.Decimal(billTotals.overdueTotal).toFixed(2),
      },
      occupancy: { occupied, capacity, rate },
      tenants: { active: activeTenants },
      tickets: { open: openTickets },
      generatedAt: new Date().toISOString(),
    };
  }
}
