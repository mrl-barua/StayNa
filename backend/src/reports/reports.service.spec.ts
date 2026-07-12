import { BadRequestException, ForbiddenException } from '@nestjs/common';
import { Prisma, Tier } from '@prisma/client';
import { ReportsService } from './reports.service';

// today is fixed by manilaToday(); tests compute dueDate relative to "now" so
// they stay valid regardless of the run date. Use a helper that subtracts days
// from the service's notion of today by constructing dueDate = today - N days.
// Simplest robust approach: drive dueDate off the real manilaToday().
import { manilaToday } from '../bills/manila-date';

function daysAgo(n: number): Date {
  const t = manilaToday();
  return new Date(t.getTime() - n * 86_400_000);
}

const D = (s: string | number) => new Prisma.Decimal(s);

function makeService(bills: any[], tier: Tier = Tier.PRO) {
  const prisma = {
    user: { findUniqueOrThrow: jest.fn().mockResolvedValue({ tier }) },
    bill: { findMany: jest.fn().mockResolvedValue(bills) },
  };
  return { service: new ReportsService(prisma as any), prisma };
}

/** A full prisma mock for revenue()/pnl(), which touch several delegates. */
function makeReportPrisma(opts: {
  tier?: Tier;
  houses?: { id: string; name: string }[];
  rooms?: { capacity: number }[];
  tenancies?: { moveIn: Date; moveOut: Date | null }[];
  revenueRows?: unknown[];
  expenseRows?: unknown[];
}) {
  const {
    tier = Tier.PRO,
    houses = [],
    rooms = [],
    tenancies = [],
    revenueRows = [],
    expenseRows = [],
  } = opts;
  const queryRaw = jest
    .fn()
    .mockResolvedValueOnce(revenueRows)
    .mockResolvedValueOnce(expenseRows);
  const prisma = {
    user: { findUniqueOrThrow: jest.fn().mockResolvedValue({ tier }) },
    boardingHouse: { findMany: jest.fn().mockResolvedValue(houses) },
    room: { findMany: jest.fn().mockResolvedValue(rooms) },
    tenancy: { findMany: jest.fn().mockResolvedValue(tenancies) },
    $queryRaw: queryRaw,
  };
  return { service: new ReportsService(prisma as any), prisma };
}

function bill(over: Partial<any> = {}) {
  return {
    id: 'b1', type: 'RENT', amount: D('500'), dueDate: daysAgo(45),
    voidedAt: null,
    payments: [], // no accepted payments → remaining = amount
    tenancy: {
      id: 't1', status: 'ACTIVE', user: { name: 'Tina Tenant' },
      room: { house: { id: 'h1', name: 'Sunrise House' } },
    },
    ...over,
  };
}

describe('ReportsService.arrears', () => {
  it('403s a non-PRO owner', async () => {
    const { service } = makeService([], Tier.FREE);
    await expect(service.arrears('o1')).rejects.toBeInstanceOf(ForbiddenException);
  });

  it('buckets a 45-day-overdue bill into b31_60 with its remaining', async () => {
    const { service } = makeService([bill({ dueDate: daysAgo(45) })]);
    const r = await service.arrears('o1');
    expect(r.houses).toHaveLength(1);
    const h = r.houses[0];
    expect(h.houseName).toBe('Sunrise House');
    const t = h.tenants[0];
    expect(t.tenantName).toBe('Tina Tenant');
    expect(t.movedOut).toBe(false);
    expect(t.bills[0].bucket).toBe('b31_60');
    expect(t.bills[0].daysPastDue).toBe(45);
    expect(t.bills[0].remaining).toBe('500.00');
    expect(t.totals.byBucket.b31_60).toBe('500.00');
    expect(h.totals.total).toBe('500.00');
    expect(r.totals.total).toBe('500.00');
  });

  it('honors bucket boundaries (30→b1_30, 31→b31_60, 90→b61_90, 91→b90)', async () => {
    const { service } = makeService([
      bill({ id: 'a', dueDate: daysAgo(30) }),
      bill({ id: 'b', dueDate: daysAgo(31) }),
      bill({ id: 'c', dueDate: daysAgo(90) }),
      bill({ id: 'd', dueDate: daysAgo(91) }),
    ]);
    const r = await service.arrears('o1');
    const byId = Object.fromEntries(r.houses[0].tenants[0].bills.map((b) => [b.billId, b.bucket]));
    expect(byId).toEqual({ a: 'b1_30', b: 'b31_60', c: 'b61_90', d: 'b90' });
  });

  it('excludes not-yet-due and voided bills, and fully-paid (remaining 0)', async () => {
    const { service } = makeService([
      bill({ id: 'future', dueDate: daysAgo(-5) }),                 // due in 5 days
      bill({ id: 'paid', dueDate: daysAgo(40),                       // accepted payment covers it
             payments: [{ amount: D('500'), status: 'ACCEPTED' }] }),
    ]);
    const r = await service.arrears('o1');
    expect(r.houses).toHaveLength(0);
    expect(r.totals.total).toBe('0.00');
  });

  it('subtracts accepted partial payments from remaining', async () => {
    const { service } = makeService([
      bill({ amount: D('500'), payments: [{ amount: D('200'), status: 'ACCEPTED' }] }),
    ]);
    const r = await service.arrears('o1');
    expect(r.houses[0].tenants[0].bills[0].remaining).toBe('300.00');
  });

  it('includes moved-out (archived) tenants who still owe, flagged movedOut', async () => {
    const { service } = makeService([
      bill({ tenancy: { id: 't9', status: 'ARCHIVED', user: { name: 'Gone Guy' },
        room: { house: { id: 'h1', name: 'Sunrise House' } } } }),
    ]);
    const r = await service.arrears('o1');
    expect(r.houses[0].tenants[0].movedOut).toBe(true);
    expect(r.houses[0].tenants[0].tenantName).toBe('Gone Guy');
  });

  it('spreads one tenant\'s bills across buckets and sums totals', async () => {
    const { service } = makeService([
      bill({ id: 'x', amount: D('500'), dueDate: daysAgo(45) }),  // b31_60
      bill({ id: 'y', amount: D('1500'), dueDate: daysAgo(100) }), // b90
    ]);
    const t = (await service.arrears('o1')).houses[0].tenants[0];
    expect(t.totals.byBucket.b31_60).toBe('500.00');
    expect(t.totals.byBucket.b90).toBe('1500.00');
    expect(t.totals.total).toBe('2000.00');
  });

  it('falls back to tenancy.tenantName for an unregistered tenant (no user row)', async () => {
    const { service } = makeService([
      bill({ tenancy: { id: 't0', status: 'ACTIVE', user: null, tenantName: 'Paper-Only Pedro',
        room: { house: { id: 'h1', name: 'Sunrise House' } } } }),
    ]);
    const r = await service.arrears('o1');
    expect(r.houses[0].tenants[0].tenantName).toBe('Paper-Only Pedro');
  });

  it('prefers the registered user name over the owner-entered tenantName', async () => {
    const { service } = makeService([
      bill({ tenancy: { id: 't1', status: 'ACTIVE', user: { name: 'Tina Tenant' }, tenantName: 'Old Paper Name',
        room: { house: { id: 'h1', name: 'Sunrise House' } } } }),
    ]);
    const r = await service.arrears('o1');
    expect(r.houses[0].tenants[0].tenantName).toBe('Tina Tenant');
  });

  it('tolerates a null tenant name (no user, no tenantName)', async () => {
    const { service } = makeService([
      bill({ tenancy: { id: 't0', status: 'ACTIVE', user: null, tenantName: null,
        room: { house: { id: 'h1', name: 'Sunrise House' } } } }),
    ]);
    const r = await service.arrears('o1');
    expect(r.houses[0].tenants[0].tenantName).toBeNull();
  });

  it('scopes the bill query to the owner (no IDOR)', async () => {
    const { service, prisma } = makeService([]);
    await service.arrears('owner-42');
    const where = prisma.bill.findMany.mock.calls[0][0].where;
    expect(where).toMatchObject({ voidedAt: null, tenancy: { room: { house: { ownerId: 'owner-42' } } } });
    // No tenancy.status filter — archived debt must be included.
    expect(where.tenancy.status).toBeUndefined();
  });
});

describe('ReportsService.getEmailSubscription / setEmailSubscription', () => {
  it('getEmailSubscription reads the flag off the user row', async () => {
    const prisma = {
      user: {
        findUniqueOrThrow: jest
          .fn()
          .mockResolvedValue({ monthlyReportEmails: true }),
      },
    };
    const service = new ReportsService(prisma as any);

    const result = await service.getEmailSubscription('o1');

    expect(result).toEqual({ enabled: true });
    expect(prisma.user.findUniqueOrThrow).toHaveBeenCalledWith(
      expect.objectContaining({ where: { id: 'o1' } }),
    );
  });

  it('setEmailSubscription writes the flag and echoes it back', async () => {
    const prisma = {
      user: {
        update: jest.fn().mockResolvedValue({ monthlyReportEmails: false }),
      },
    };
    const service = new ReportsService(prisma as any);

    const result = await service.setEmailSubscription('o1', false);

    expect(result).toEqual({ enabled: false });
    expect(prisma.user.update).toHaveBeenCalledWith(
      expect.objectContaining({
        where: { id: 'o1' },
        data: { monthlyReportEmails: false },
      }),
    );
  });
});

describe('ReportsService.revenue', () => {
  it('403s a non-PRO owner', async () => {
    const { service } = makeReportPrisma({ tier: Tier.STANDARD });
    await expect(
      service.revenue('o1', {}),
    ).rejects.toBeInstanceOf(ForbiddenException);
  });

  it('rejects a `from` after `to`', async () => {
    const { service } = makeReportPrisma({});
    await expect(
      service.revenue('o1', { from: '2026-07-01', to: '2026-06-01' }),
    ).rejects.toBeInstanceOf(BadRequestException);
  });

  it('rejects a range spanning more than 120 months', async () => {
    const { service } = makeReportPrisma({});
    await expect(
      service.revenue('o1', { from: '2016-01-01', to: '2026-07-01' }),
    ).rejects.toBeInstanceOf(BadRequestException);
  });

  it('computes one month of revenue + occupancy for one house', async () => {
    const { service, prisma } = makeReportPrisma({
      houses: [{ id: 'h1', name: 'Sunrise House' }],
      rooms: [{ capacity: 2 }, { capacity: 3 }],
      tenancies: [{ moveIn: new Date('2026-01-01'), moveOut: null }],
      revenueRows: [
        { month: '2026-06', houseId: 'h1', houseName: 'Sunrise House', collected: '5000' },
      ],
    });

    const r = await service.revenue('o1', { from: '2026-06-01', to: '2026-06-30' });

    expect(r.period).toEqual({ from: '2026-06-01', to: '2026-06-30' });
    expect(r.houseId).toBeNull();
    expect(r.months).toEqual([
      { month: '2026-06', revenue: '5000.00', occupancyRate: 0.2 },
    ]);
    expect(r.totals).toEqual({ revenue: '5000.00' });
    expect(r.houses).toEqual([
      {
        houseId: 'h1',
        houseName: 'Sunrise House',
        months: [{ month: '2026-06', revenue: '5000.00' }],
        total: '5000.00',
      },
    ]);
  });

  it('zero-fills a house/month with no revenue rows', async () => {
    const { service, prisma } = makeReportPrisma({
      houses: [{ id: 'h1', name: 'Sunrise House' }],
      rooms: [],
      tenancies: [],
      revenueRows: [],
    });

    const r = await service.revenue('o1', { from: '2026-06-01', to: '2026-06-30' });

    expect(r.months[0].revenue).toBe('0.00');
    expect(r.months[0].occupancyRate).toBe(0);
    expect(r.houses[0].total).toBe('0.00');
  });

  it('houseId narrows the houses query and echoes back in the response', async () => {
    const { service, prisma } = makeReportPrisma({
      houses: [{ id: 'h1', name: 'Sunrise House' }],
    });

    const r = await service.revenue('o1', {
      from: '2026-06-01',
      to: '2026-06-30',
      houseId: 'h1',
    });

    expect(r.houseId).toBe('h1');
    expect(prisma.boardingHouse.findMany).toHaveBeenCalledWith(
      expect.objectContaining({ where: { ownerId: 'o1', id: 'h1' } }),
    );
  });
});

describe('ReportsService.pnl', () => {
  it('403s a non-PRO owner', async () => {
    const { service } = makeReportPrisma({ tier: Tier.FREE });
    await expect(service.pnl('o1', {})).rejects.toBeInstanceOf(
      ForbiddenException,
    );
  });

  it('rejects a `from` after `to`', async () => {
    const { service } = makeReportPrisma({});
    await expect(
      service.pnl('o1', { from: '2026-07-01', to: '2026-06-01' }),
    ).rejects.toBeInstanceOf(BadRequestException);
  });

  it('computes revenue - expenses = net, zero-filling every category', async () => {
    const { service } = makeReportPrisma({
      houses: [{ id: 'h1', name: 'Sunrise House' }],
      revenueRows: [
        { month: '2026-06', houseId: 'h1', houseName: 'Sunrise House', collected: '5000' },
      ],
      expenseRows: [
        { month: '2026-06', houseId: 'h1', category: 'UTILITIES', total: '1200' },
      ],
    });

    const r = await service.pnl('o1', { from: '2026-06-01', to: '2026-06-30' });

    expect(r.months).toEqual([
      {
        month: '2026-06',
        revenue: '5000.00',
        expenses: '1200.00',
        net: '3800.00',
        expensesByCategory: [
          { category: 'REPAIRS', amount: '0.00' },
          { category: 'UTILITIES', amount: '1200.00' },
          { category: 'SUPPLIES', amount: '0.00' },
          { category: 'TAXES', amount: '0.00' },
          { category: 'OTHER', amount: '0.00' },
        ],
      },
    ]);
    expect(r.totals).toEqual({ revenue: '5000.00', expenses: '1200.00', net: '3800.00' });
    expect(r.houses).toEqual([
      {
        houseId: 'h1',
        houseName: 'Sunrise House',
        months: r.months,
        totals: { revenue: '5000.00', expenses: '1200.00', net: '3800.00' },
      },
    ]);
  });

  it('a house with no revenue and no expenses reports all zeros', async () => {
    const { service } = makeReportPrisma({
      houses: [{ id: 'h1', name: 'Sunrise House' }],
    });

    const r = await service.pnl('o1', { from: '2026-06-01', to: '2026-06-30' });

    expect(r.months[0]).toMatchObject({ revenue: '0.00', expenses: '0.00', net: '0.00' });
  });
});
