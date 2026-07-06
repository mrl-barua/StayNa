import { ForbiddenException, Injectable } from '@nestjs/common';
import {
  PaymentStatus,
  Prisma,
  TenancyStatus,
  TicketStatus,
  Tier,
} from '@prisma/client';
import { withDerivedStatus } from '../bills/bill-status';
import { manilaToday } from '../bills/manila-date';
import {
  OCCUPANT_TENANCIES,
  occupantsFromTenancies,
} from '../common/room-occupancy';
import { PrismaService } from '../prisma/prisma.service';
import { DashboardSummary } from './dto/dashboard.dto';

const ZERO = new Prisma.Decimal(0);
const ymd = (d: Date) => d.toISOString().slice(0, 10);
const ym = (d: Date) =>
  `${d.getUTCFullYear()}-${String(d.getUTCMonth() + 1).padStart(2, '0')}`;
const sum = (xs: Prisma.Decimal[]) => xs.reduce((a, b) => a.plus(b), ZERO);

@Injectable()
export class DashboardService {
  constructor(private readonly prisma: PrismaService) {}

  /**
   * Owner-wide metrics for the Pro dashboard: revenue (collected, outstanding,
   * 6-month trend), the payment-review queue, overdue bills, occupancy, active
   * tenants, and open tickets. Every query is scoped to the owner's houses;
   * money math stays in Prisma.Decimal. Gated on the owner's PRO tier.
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

    // --- Revenue: accepted payments across the trailing 6 months ---
    const acceptedPayments = await this.prisma.paymentSubmission.findMany({
      where: {
        status: PaymentStatus.ACCEPTED,
        decidedAt: { gte: seriesStart, lt: nextMonthStart },
        bill: ownerBillScope,
      },
      select: { amount: true, decidedAt: true },
    });

    // Zero-filled month buckets, oldest → newest.
    const buckets = new Map<string, Prisma.Decimal>();
    for (let i = 0; i < 6; i++) {
      buckets.set(ym(new Date(Date.UTC(y, m - 5 + i, 1))), ZERO);
    }
    let collectedThisMonth = ZERO;
    for (const p of acceptedPayments) {
      const key = ym(p.decidedAt!);
      buckets.set(key, (buckets.get(key) ?? ZERO).plus(p.amount));
      if (p.decidedAt! >= monthStart) {
        collectedThisMonth = collectedThisMonth.plus(p.amount);
      }
    }
    const series = [...buckets.entries()].map(([month, collected]) => ({
      month,
      collected: collected.toFixed(2),
    }));

    // --- Outstanding & overdue: across non-archived tenancies ---
    const bills = await this.prisma.bill.findMany({
      where: {
        voidedAt: null,
        tenancy: {
          status: { not: TenancyStatus.ARCHIVED },
          room: { house: { ownerId } },
        },
      },
      select: {
        amount: true,
        dueDate: true,
        payments: { select: { amount: true, status: true } },
      },
    });
    let outstanding = ZERO;
    let overdueCount = 0;
    let overdueTotal = ZERO;
    for (const bill of bills) {
      const derived = withDerivedStatus(bill, today);
      const remaining = bill.amount.minus(derived.approvedTotal);
      if (remaining.gt(0)) outstanding = outstanding.plus(remaining);
      if (derived.status === 'OVERDUE') {
        overdueCount++;
        overdueTotal = overdueTotal.plus(remaining);
      }
    }

    // --- Pending payments (the owner's review queue) ---
    const pending = await this.prisma.paymentSubmission.findMany({
      where: { status: PaymentStatus.PENDING, bill: ownerBillScope },
      select: { amount: true },
    });

    // --- Occupancy (mirrors houses.service.list): non-archived rooms,
    // occupants = tenancies + active guests (the create-tenancy definition) ---
    const rooms = await this.prisma.room.findMany({
      where: { archivedAt: null, house: { ownerId } },
      select: {
        capacity: true,
        tenancies: OCCUPANT_TENANCIES,
      },
    });
    const capacity = rooms.reduce((s, r) => s + r.capacity, 0);
    const occupied = rooms.reduce(
      (s, r) => s + occupantsFromTenancies(r.tenancies),
      0,
    );
    const rate = capacity > 0 ? Number((occupied / capacity).toFixed(4)) : 0;

    // --- Active tenants & open tickets ---
    const activeTenants = await this.prisma.tenancy.count({
      where: { status: TenancyStatus.ACTIVE, room: { house: { ownerId } } },
    });
    const openTickets = await this.prisma.ticket.count({
      where: {
        status: { in: [TicketStatus.OPEN, TicketStatus.IN_PROGRESS] },
        tenancy: { room: { house: { ownerId } } },
      },
    });

    return {
      period: { from: ymd(monthStart), to: ymd(today) },
      revenue: {
        collectedThisMonth: collectedThisMonth.toFixed(2),
        outstanding: outstanding.toFixed(2),
        series,
      },
      pendingPayments: {
        count: pending.length,
        total: sum(pending.map((p) => p.amount)).toFixed(2),
      },
      overdueBills: { count: overdueCount, total: overdueTotal.toFixed(2) },
      occupancy: { occupied, capacity, rate },
      tenants: { active: activeTenants },
      tickets: { open: openTickets },
      generatedAt: new Date().toISOString(),
    };
  }
}
