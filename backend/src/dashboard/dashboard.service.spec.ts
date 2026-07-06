import { ForbiddenException } from '@nestjs/common';
import { Test, TestingModule } from '@nestjs/testing';
import { PaymentStatus, Prisma, Tier } from '@prisma/client';
import { manilaToday } from '../bills/manila-date';
import { PrismaService } from '../prisma/prisma.service';
import { DashboardService } from './dashboard.service';

const D = (v: number) => new Prisma.Decimal(v);
const PAST = new Date('2020-01-01T00:00:00.000Z');
const FUTURE = new Date('2999-01-01T00:00:00.000Z');

// A payment accepted this calendar month — used for the revenue assertions.
const today = manilaToday();
const thisMonth = new Date(
  Date.UTC(today.getUTCFullYear(), today.getUTCMonth(), 5),
);

async function buildService(prismaMock: object): Promise<DashboardService> {
  const module: TestingModule = await Test.createTestingModule({
    providers: [
      DashboardService,
      { provide: PrismaService, useValue: prismaMock },
    ],
  }).compile();
  return module.get<DashboardService>(DashboardService);
}

function prismaWith(tier: Tier = Tier.PRO) {
  return {
    user: { findUniqueOrThrow: jest.fn().mockResolvedValue({ tier }) },
    paymentSubmission: {
      findMany: jest
        .fn()
        // 1st call: accepted payments for the revenue series
        .mockResolvedValueOnce([{ amount: D(8000), decidedAt: thisMonth }])
        // 2nd call: pending payments (review queue)
        .mockResolvedValueOnce([{ amount: D(2000) }]),
    },
    bill: {
      findMany: jest.fn().mockResolvedValue([
        // overdue: due in the past, nothing accepted → remaining 8000
        { amount: D(8000), dueDate: PAST, payments: [] },
        // paid: due in the past, fully accepted → remaining 0
        {
          amount: D(5000),
          dueDate: PAST,
          payments: [{ amount: D(5000), status: PaymentStatus.ACCEPTED }],
        },
        // unpaid but not yet due → counts toward outstanding, not overdue
        { amount: D(3000), dueDate: FUTURE, payments: [] },
      ]),
    },
    room: {
      // Occupants = tenancies + active guests (create-tenancy definition):
      // room 1 has 1 tenancy hosting 0 guests, room 2 has 1 tenancy + 1 guest.
      findMany: jest.fn().mockResolvedValue([
        { capacity: 2, tenancies: [{ _count: { guests: 0 } }] },
        {
          capacity: 3,
          tenancies: [{ _count: { guests: 1 } }],
        },
      ]),
    },
    tenancy: { count: jest.fn().mockResolvedValue(3) },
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
    expect(s.revenue.series[5].collected).toBe('8000.00');
    expect(s.overdueBills).toEqual({ count: 1, total: '8000.00' });
    expect(s.pendingPayments).toEqual({ count: 1, total: '2000.00' });
    expect(s.occupancy).toEqual({ occupied: 3, capacity: 5, rate: 0.6 });
    expect(s.tenants).toEqual({ active: 3 });
    expect(s.tickets).toEqual({ open: 2 });
  });

  it('throws Forbidden when the owner is not on PRO', async () => {
    const svc = await buildService(prismaWith(Tier.FREE));
    await expect(svc.getSummary('owner-1')).rejects.toThrow(ForbiddenException);
  });
});
