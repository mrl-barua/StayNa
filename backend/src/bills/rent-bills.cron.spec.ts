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
  userId?: string;
  moveOut?: Date;
}) {
  return {
    id: 'tenancy-1',
    dueDay: 15,
    moveIn: new Date(Date.UTC(2026, 0, 1)), // 2026-01-01
    moveOut: null,
    monthlyRent: new Prisma.Decimal(5000),
    status: TenancyStatus.ACTIVE,
    ...overrides,
  };
}

function buildCron(
  billCreateMock: jest.Mock,
  billFindFirstMock?: jest.Mock,
  lockAcquired = true,
) {
  // The cron body runs under withCronLock: $transaction hands the helper a tx
  // whose pg_try_advisory_xact_lock result we script.
  const lockQueryRaw = jest.fn().mockResolvedValue([{ locked: lockAcquired }]);
  const prisma = {
    $transaction: jest.fn(
      (cb: (tx: { $queryRaw: jest.Mock }) => Promise<unknown>) =>
        cb({ $queryRaw: lockQueryRaw }),
    ),
    tenancy: {
      findMany: jest.fn(),
    },
    bill: {
      create: billCreateMock,
      // Existence pre-check (voided included). Default: nothing billed yet.
      findFirst: billFindFirstMock ?? jest.fn().mockResolvedValue(null),
    },
  };
  // RentBillsCron expects PrismaService + NotificationsService — cast as any.
  const notifications = { create: jest.fn() };

  const cron = new RentBillsCron(prisma as any, notifications as any);
  return { cron, prisma, notifications, lockQueryRaw };
}

// ── tests ──────────────────────────────────────────────────────────────────

describe('RentBillsCron.generateRentBills()', () => {
  it('advisory lock held elsewhere → skips the whole run (no reads, no writes)', async () => {
    const billCreate = jest.fn();
    const { cron, prisma, lockQueryRaw } = buildCron(
      billCreate,
      undefined,
      false, // pg_try_advisory_xact_lock says another instance owns this run
    );

    await cron.generateRentBills();

    expect(lockQueryRaw).toHaveBeenCalledTimes(1);
    expect(prisma.tenancy.findMany).not.toHaveBeenCalled();
    expect(billCreate).not.toHaveBeenCalled();
  });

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

  it("voided RENT bill's period is not regenerated (waive semantics) and the tenant is not re-notified", async () => {
    // The period was billed once and the owner voided it ("waive this month").
    // The pre-check must see that voided row and skip creation — otherwise the
    // partial unique index (live rows only) would let create() resurrect it.
    const findFirst = jest
      .fn()
      .mockImplementation(({ where }: { where: { type: BillType } }) =>
        Promise.resolve(
          where.type === BillType.RENT ? { id: 'voided-rent-bill' } : null,
        ),
      );
    const billCreate = jest.fn().mockResolvedValue({
      id: 'guest-bill-1',
      description: 'Guest fee for June 2026 (Frank)',
      amount: new Prisma.Decimal(100),
    });
    const { cron, prisma, notifications } = buildCron(billCreate, findFirst);

    prisma.tenancy.findMany.mockResolvedValue([
      makeTenancy({
        userId: 'tenant-user-1', // registered tenant, so notifications apply
        guests: [{ name: 'Frank', feeAmount: new Prisma.Decimal(100) }],
      }),
    ]);

    await cron.generateRentBills();

    // The RENT period stays waived; the independent GUEST bill still generates.
    expect(billCreate).toHaveBeenCalledTimes(1);
    const [onlyCall] = billCreate.mock.calls as [
      { data: Prisma.BillUncheckedCreateInput },
    ][];
    expect(onlyCall[0].data.type).toBe(BillType.GUEST);
    // Exactly one "new bill" notification — none for the waived RENT period.
    expect(notifications.create).toHaveBeenCalledTimes(1);

    // Regression pin: the pre-check must NOT filter on voidedAt — a voided
    // bill still claims its (tenancyId, type, period).
    const preCheck = findFirst.mock.calls[0][0] as {
      where: Record<string, unknown>;
    };
    expect(preCheck.where).toEqual({
      tenancyId: 'tenancy-1',
      type: BillType.RENT,
      period: '2026-06',
    });
  });

  it("voided GUEST bill's period is not regenerated while the RENT bill still is", async () => {
    const findFirst = jest
      .fn()
      .mockImplementation(({ where }: { where: { type: BillType } }) =>
        Promise.resolve(
          where.type === BillType.GUEST ? { id: 'voided-guest-bill' } : null,
        ),
      );
    const billCreate = jest.fn().mockResolvedValue({});
    const { cron, prisma } = buildCron(billCreate, findFirst);

    prisma.tenancy.findMany.mockResolvedValue([
      makeTenancy({
        guests: [{ name: 'Grace', feeAmount: new Prisma.Decimal(150) }],
      }),
    ]);

    await cron.generateRentBills();

    expect(billCreate).toHaveBeenCalledTimes(1);
    const [onlyCall] = billCreate.mock.calls as [
      { data: Prisma.BillUncheckedCreateInput },
    ][];
    expect(onlyCall[0].data.type).toBe(BillType.RENT);
  });

  it('moveOut before the due date → NO bill for that period (ghost-bill guard)', async () => {
    // Tenant moves out 2026-06-12; the June bill is due 2026-06-15 and would
    // otherwise still be generated inside the 7-day lead window.
    const billCreate = jest.fn().mockResolvedValue({});
    const { cron, prisma, notifications } = buildCron(billCreate);

    prisma.tenancy.findMany.mockResolvedValue([
      makeTenancy({
        userId: 'tenant-user-1',
        guests: [{ name: 'Hank', feeAmount: new Prisma.Decimal(100) }],
        moveOut: new Date(Date.UTC(2026, 5, 12)), // 2026-06-12
      }),
    ]);

    await cron.generateRentBills();

    // Neither RENT nor GUEST — the whole period is after the move-out.
    expect(billCreate).not.toHaveBeenCalled();
    expect(notifications.create).not.toHaveBeenCalled();
  });

  it('moveOut on/after the due date → the period still bills normally', async () => {
    const billCreate = jest.fn().mockResolvedValue({});
    const { cron, prisma } = buildCron(billCreate);

    prisma.tenancy.findMany.mockResolvedValue([
      makeTenancy({
        guests: [],
        moveOut: new Date(Date.UTC(2026, 5, 15)), // due date itself
      }),
    ]);

    await cron.generateRentBills();

    expect(billCreate).toHaveBeenCalledTimes(1); // June RENT bill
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
