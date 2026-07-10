import { ForbiddenException } from '@nestjs/common';
import { Test, TestingModule } from '@nestjs/testing';
import { Prisma, Tier } from '@prisma/client';
import { manilaToday } from '../bills/manila-date';
import { PrismaService } from '../prisma/prisma.service';
import { DashboardService } from './dashboard.service';

const D = (v: number) => new Prisma.Decimal(v);

// The bucket key of the current calendar month (what the SQL rollup emits).
const today = manilaToday();
const thisMonthKey = `${today.getUTCFullYear()}-${String(
  today.getUTCMonth() + 1,
).padStart(2, '0')}`;

async function buildService(prismaMock: object): Promise<DashboardService> {
  const module: TestingModule = await Test.createTestingModule({
    providers: [
      DashboardService,
      { provide: PrismaService, useValue: prismaMock },
    ],
  }).compile();
  return module.get<DashboardService>(DashboardService);
}

/**
 * The heavy rollups run as two $queryRaw statements (revenue-by-month, then
 * bill totals) plus Prisma aggregates/counts; the mock answers them in call
 * order. Shapes mirror what Postgres returns: SUM(...)::text as strings,
 * COUNT(...)::int as numbers.
 */
function prismaWith(tier: Tier = Tier.PRO) {
  return {
    user: { findUniqueOrThrow: jest.fn().mockResolvedValue({ tier }) },
    $queryRaw: jest
      .fn()
      // 1st: accepted-revenue by month — ₱8000 collected this month
      .mockResolvedValueOnce([
        { month: thisMonthKey, collected: '8000.00' },
      ])
      // 2nd: bill totals — 8000 overdue + 3000 not-yet-due outstanding
      .mockResolvedValueOnce([
        { outstanding: '11000.00', overdueCount: 1, overdueTotal: '8000.00' },
      ]),
    paymentSubmission: {
      // Pending review queue: 1 submission totalling ₱2000.
      aggregate: jest
        .fn()
        .mockResolvedValue({ _count: 1, _sum: { amount: D(2000) } }),
    },
    room: {
      // Non-archived capacity across the owner's rooms.
      aggregate: jest.fn().mockResolvedValue({ _sum: { capacity: 5 } }),
    },
    // 1st count: occupying (non-archived) tenancies = 2; 2nd: ACTIVE = 3.
    tenancy: {
      count: jest.fn().mockResolvedValueOnce(2).mockResolvedValueOnce(3),
    },
    // Active guests take a slot too: 2 tenancies + 1 guest = 3 occupied.
    guest: { count: jest.fn().mockResolvedValue(1) },
    ticket: { count: jest.fn().mockResolvedValue(2) },
  };
}

describe('DashboardService.getSummary', () => {
  it('aggregates revenue, outstanding, overdue, occupancy, and counts', async () => {
    const svc = await buildService(prismaWith());

    const s = await svc.getSummary('owner-1');

    expect(s.revenue.collectedThisMonth).toBe('8000.00');
    // outstanding = 8000 (overdue) + 0 (paid) + 3000 (not due) = 11000
    expect(s.revenue.outstanding).toBe('11000.00');
    expect(s.revenue.series).toHaveLength(6);
    // most recent bucket holds this month's 8000
    expect(s.revenue.series[5]).toEqual({
      month: thisMonthKey,
      collected: '8000.00',
    });
    // older buckets are zero-filled
    expect(s.revenue.series[0].collected).toBe('0.00');
    expect(s.overdueBills).toEqual({ count: 1, total: '8000.00' });
    expect(s.pendingPayments).toEqual({ count: 1, total: '2000.00' });
    expect(s.occupancy).toEqual({ occupied: 3, capacity: 5, rate: 0.6 });
    expect(s.tenants).toEqual({ active: 3 });
    expect(s.tickets).toEqual({ open: 2 });
  });

  it('returns an all-zero summary when the owner has no data yet', async () => {
    const prisma = {
      user: { findUniqueOrThrow: jest.fn().mockResolvedValue({ tier: Tier.PRO }) },
      $queryRaw: jest
        .fn()
        .mockResolvedValueOnce([]) // no accepted payments at all
        .mockResolvedValueOnce([
          { outstanding: '0', overdueCount: 0, overdueTotal: '0' },
        ]),
      paymentSubmission: {
        aggregate: jest
          .fn()
          .mockResolvedValue({ _count: 0, _sum: { amount: null } }),
      },
      room: {
        aggregate: jest.fn().mockResolvedValue({ _sum: { capacity: null } }),
      },
      tenancy: { count: jest.fn().mockResolvedValue(0) },
      guest: { count: jest.fn().mockResolvedValue(0) },
      ticket: { count: jest.fn().mockResolvedValue(0) },
    };
    const svc = await buildService(prisma);

    const s = await svc.getSummary('owner-1');

    expect(s.revenue.collectedThisMonth).toBe('0.00');
    expect(s.revenue.outstanding).toBe('0.00');
    expect(s.revenue.series).toHaveLength(6);
    expect(s.revenue.series.every((p) => p.collected === '0.00')).toBe(true);
    expect(s.overdueBills).toEqual({ count: 0, total: '0.00' });
    expect(s.pendingPayments).toEqual({ count: 0, total: '0.00' });
    expect(s.occupancy).toEqual({ occupied: 0, capacity: 0, rate: 0 });
  });

  it('throws Forbidden when the owner is not on PRO', async () => {
    const svc = await buildService(prismaWith(Tier.FREE));
    await expect(svc.getSummary('owner-1')).rejects.toThrow(ForbiddenException);
  });
});
