/**
 * Unit tests for RentBillsCron.generateRentBills()
 *
 * Fixed Manila date: 2026-06-10 (UTC midnight).
 * Tenancy dueDay=15, moveIn=2026-01-01:
 *   offset=0 → dueDate 2026-06-15, distance +5 days ≤ 7 → IN WINDOW
 *   offset=1 → dueDate 2026-07-15, distance +35 days > 7   → OUT
 * So each run generates exactly one period (2026-06) per tenancy.
 */

import { Prisma, BillType, TenancyStatus } from '@prisma/client';

// Fix Manila today to 2026-06-10 so the lead-window math is deterministic.
jest.mock('./manila-date', () => ({
  manilaToday: () => new Date(Date.UTC(2026, 5, 10)), // 2026-06-10
}));

import { RentBillsCron } from './rent-bills.cron';

// ── helpers ────────────────────────────────────────────────────────────────

function makeP2002(): Prisma.PrismaClientKnownRequestError {
  return new Prisma.PrismaClientKnownRequestError('Unique constraint failed', {
    code: 'P2002',
    clientVersion: 'test',
  });
}

function makeTenancy(overrides: {
  guests: Array<{ name: string; feeAmount: Prisma.Decimal }>;
}) {
  return {
    id: 'tenancy-1',
    dueDay: 15,
    moveIn: new Date(Date.UTC(2026, 0, 1)), // 2026-01-01
    monthlyRent: new Prisma.Decimal(5000),
    status: TenancyStatus.ACTIVE,
    ...overrides,
  };
}

function buildCron(billCreateMock: jest.Mock) {
  const prisma = {
    tenancy: {
      findMany: jest.fn(),
    },
    bill: {
      create: billCreateMock,
    },
  };
  // RentBillsCron expects PrismaService + NotificationsService — cast as any.
  const notifications = { create: jest.fn() };

  const cron = new RentBillsCron(prisma as any, notifications as any);
  return { cron, prisma };
}

// ── tests ──────────────────────────────────────────────────────────────────

describe('RentBillsCron.generateRentBills()', () => {
  it('tenancy with 2 active guests → creates RENT bill and GUEST bill with combined amount and both names', async () => {
    const billCreate = jest.fn().mockResolvedValue({});
    const { cron, prisma } = buildCron(billCreate);

    prisma.tenancy.findMany.mockResolvedValue([
      makeTenancy({
        guests: [
          { name: 'Alice', feeAmount: new Prisma.Decimal(100) },
          { name: 'Bob', feeAmount: new Prisma.Decimal(150) },
        ],
      }),
    ]);

    await cron.generateRentBills();

    // Two bill.create calls: one RENT, one GUEST
    expect(billCreate).toHaveBeenCalledTimes(2);

    const calls = billCreate.mock.calls.map(
      (c: [{ data: Prisma.BillUncheckedCreateInput }]) => c[0].data,
    );
    const rentCall = calls.find((d) => d.type === BillType.RENT);
    const guestCall = calls.find((d) => d.type === BillType.GUEST);

    expect(rentCall).toBeDefined();
    expect(guestCall).toBeDefined();

    // GUEST bill amount = 100 + 150 = 250
    expect(
      new Prisma.Decimal(guestCall!.amount as string | number).equals(250),
    ).toBe(true);

    // Description contains both guest names
    expect(guestCall!.description).toContain('Alice');
    expect(guestCall!.description).toContain('Bob');

    // Period is 2026-06
    expect(rentCall!.period).toBe('2026-06');
    expect(guestCall!.period).toBe('2026-06');
  });

  it('tenancy with NO active guests → only RENT bill, no GUEST bill', async () => {
    const billCreate = jest.fn().mockResolvedValue({});
    const { cron, prisma } = buildCron(billCreate);

    prisma.tenancy.findMany.mockResolvedValue([makeTenancy({ guests: [] })]);

    await cron.generateRentBills();

    expect(billCreate).toHaveBeenCalledTimes(1);
    const [firstCall] = billCreate.mock.calls as [
      { data: Prisma.BillUncheckedCreateInput },
    ][];
    expect(firstCall[0].data.type).toBe(BillType.RENT);
  });

  it('independence: RENT P2002 collision does NOT skip the GUEST bill', async () => {
    // RENT create throws P2002 (already exists); GUEST create succeeds.
    const billCreate = jest
      .fn()
      .mockImplementationOnce(() => Promise.reject(makeP2002())) // RENT → P2002
      .mockResolvedValueOnce({}); // GUEST → success

    const { cron, prisma } = buildCron(billCreate);

    prisma.tenancy.findMany.mockResolvedValue([
      makeTenancy({
        guests: [{ name: 'Carol', feeAmount: new Prisma.Decimal(200) }],
      }),
    ]);

    await cron.generateRentBills();

    // bill.create must have been called TWICE: once for RENT (P2002) and once for GUEST (success)
    expect(billCreate).toHaveBeenCalledTimes(2);

    const calls = billCreate.mock.calls.map(
      (c: [{ data: Prisma.BillUncheckedCreateInput }]) => c[0].data,
    );
    expect(calls.some((d) => d.type === BillType.GUEST)).toBe(true);
  });

  it('all-free guests (total fee = 0) → no GUEST bill created', async () => {
    const billCreate = jest.fn().mockResolvedValue({});
    const { cron, prisma } = buildCron(billCreate);

    prisma.tenancy.findMany.mockResolvedValue([
      makeTenancy({
        guests: [
          { name: 'Dave', feeAmount: new Prisma.Decimal(0) },
          { name: 'Eve', feeAmount: new Prisma.Decimal(0) },
        ],
      }),
    ]);

    await cron.generateRentBills();

    // Only the RENT bill — no GUEST bill for ₱0 total
    expect(billCreate).toHaveBeenCalledTimes(1);
    const [firstCall] = billCreate.mock.calls as [
      { data: Prisma.BillUncheckedCreateInput },
    ][];
    expect(firstCall[0].data.type).toBe(BillType.RENT);
  });
});
