/**
 * Unit tests for TemplateBillsCron.generateTemplateBills()
 *
 * Fixed Manila date: 2026-06-10 (UTC midnight), same as the rent cron spec.
 * Template dueDay=15, tenancies moveIn=2026-01-01:
 *   offset=0 → dueDate 2026-06-15, distance +5 days ≤ 7 → IN WINDOW
 *   offset=1 → dueDate 2026-07-15, distance +35 days > 7   → OUT
 * So each run generates exactly one period (2026-06) per template×tenancy.
 */

import { Prisma, BillType, TenancyStatus } from '@prisma/client';

// Fix Manila today to 2026-06-10 so the lead-window math is deterministic.
jest.mock('./manila-date', () => ({
  manilaToday: () => new Date(Date.UTC(2026, 5, 10)), // 2026-06-10
}));

import { TemplateBillsCron } from './template-bills.cron';

// ── helpers ────────────────────────────────────────────────────────────────

function makeP2002(): Prisma.PrismaClientKnownRequestError {
  return new Prisma.PrismaClientKnownRequestError('Unique constraint failed', {
    code: 'P2002',
    clientVersion: 'test',
  });
}

function makeTemplate(overrides: Partial<Record<string, unknown>> = {}) {
  return {
    id: 'template-1',
    houseId: 'house-1',
    tenancyId: null,
    description: 'Electricity',
    amount: new Prisma.Decimal(450),
    dueDay: 15,
    active: true,
    ...overrides,
  };
}

function makeTenancy(id: string, overrides: Partial<Record<string, unknown>> = {}) {
  return {
    id,
    userId: null,
    moveIn: new Date(Date.UTC(2026, 0, 1)), // 2026-01-01
    moveOut: null,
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
    billTemplate: {
      findMany: jest.fn().mockResolvedValue([]),
    },
    tenancy: {
      findMany: jest.fn().mockResolvedValue([]),
    },
    bill: {
      create: billCreateMock,
      // Existence pre-check (voided included). Default: nothing billed yet.
      findFirst: billFindFirstMock ?? jest.fn().mockResolvedValue(null),
    },
  };
  const notifications = { create: jest.fn() };

  const cron = new TemplateBillsCron(prisma as any, notifications as any);
  return { cron, prisma, notifications, lockQueryRaw };
}

// ── tests ──────────────────────────────────────────────────────────────────

describe('TemplateBillsCron.generateTemplateBills()', () => {
  it('advisory lock held elsewhere → skips the whole run (no reads, no writes)', async () => {
    const billCreate = jest.fn();
    const { cron, prisma, lockQueryRaw } = buildCron(
      billCreate,
      undefined,
      false, // pg_try_advisory_xact_lock says another instance owns this run
    );

    await cron.generateTemplateBills();

    expect(lockQueryRaw).toHaveBeenCalledTimes(1);
    expect(prisma.billTemplate.findMany).not.toHaveBeenCalled();
    expect(billCreate).not.toHaveBeenCalled();
  });

  it('query pins: only active templates on non-archived houses; only ACTIVE tenancies', async () => {
    const billCreate = jest.fn().mockResolvedValue({});
    const { cron, prisma } = buildCron(billCreate);
    prisma.billTemplate.findMany.mockResolvedValue([makeTemplate()]);
    prisma.tenancy.findMany.mockResolvedValue([makeTenancy('tenancy-1')]);

    await cron.generateTemplateBills();

    const templateWhere = prisma.billTemplate.findMany.mock.calls[0][0] as {
      where: Record<string, unknown>;
    };
    expect(templateWhere.where).toEqual({
      active: true,
      house: { archivedAt: null },
    });
    const tenancyWhere = prisma.tenancy.findMany.mock.calls[0][0] as {
      where: Record<string, unknown>;
    };
    expect(tenancyWhere.where).toEqual({
      status: TenancyStatus.ACTIVE,
      room: { houseId: 'house-1' },
    });
  });

  it('house-wide template fans out: one EXTRA bill per ACTIVE tenancy with amount, period and templateId', async () => {
    const billCreate = jest.fn().mockResolvedValue({
      id: 'bill-1',
      description: 'Electricity for June 2026',
      amount: new Prisma.Decimal(450),
    });
    const { cron, prisma, notifications } = buildCron(billCreate);
    prisma.billTemplate.findMany.mockResolvedValue([makeTemplate()]);
    prisma.tenancy.findMany.mockResolvedValue([
      makeTenancy('tenancy-1', { userId: 'user-1' }),
      makeTenancy('tenancy-2'), // unregistered — billed but not notified
    ]);

    await cron.generateTemplateBills();

    expect(billCreate).toHaveBeenCalledTimes(2);
    const calls = billCreate.mock.calls.map(
      (c: [{ data: Prisma.BillUncheckedCreateInput }]) => c[0].data,
    );
    for (const data of calls) {
      expect(data.type).toBe(BillType.EXTRA);
      expect(data.templateId).toBe('template-1');
      expect(data.period).toBe('2026-06');
      expect(data.description).toBe('Electricity for June 2026');
      expect(data.dueDate).toEqual(new Date(Date.UTC(2026, 5, 15)));
      expect(
        new Prisma.Decimal(data.amount as unknown as string | number).equals(
          450,
        ),
      ).toBe(true);
    }
    expect(calls.map((d) => d.tenancyId).sort()).toEqual([
      'tenancy-1',
      'tenancy-2',
    ]);
    // Only the registered tenant gets the "new bill" notification.
    expect(notifications.create).toHaveBeenCalledTimes(1);
    expect(notifications.create.mock.calls[0][0]).toMatchObject({
      userId: 'user-1',
    });
  });

  it('tenancy-scoped template bills ONLY that tenancy', async () => {
    const billCreate = jest.fn().mockResolvedValue({});
    const { cron, prisma } = buildCron(billCreate);
    prisma.billTemplate.findMany.mockResolvedValue([
      makeTemplate({ tenancyId: 'tenancy-2' }),
    ]);
    prisma.tenancy.findMany.mockResolvedValue([
      makeTenancy('tenancy-1'),
      makeTenancy('tenancy-2'),
    ]);

    await cron.generateTemplateBills();

    expect(billCreate).toHaveBeenCalledTimes(1);
    const [onlyCall] = billCreate.mock.calls as [
      { data: Prisma.BillUncheckedCreateInput },
    ][];
    expect(onlyCall[0].data.tenancyId).toBe('tenancy-2');
  });

  it("voided template bill's period is not recreated (waive semantics) and the tenant is not re-notified", async () => {
    // The period was billed once and the owner voided it ("waive this month").
    // The pre-check must see that voided row and skip creation — otherwise the
    // partial unique index (live rows only) would let create() resurrect it.
    const findFirst = jest.fn().mockResolvedValue({ id: 'voided-bill' });
    const billCreate = jest.fn();
    const { cron, prisma, notifications } = buildCron(billCreate, findFirst);
    prisma.billTemplate.findMany.mockResolvedValue([makeTemplate()]);
    prisma.tenancy.findMany.mockResolvedValue([
      makeTenancy('tenancy-1', { userId: 'user-1' }),
    ]);

    await cron.generateTemplateBills();

    expect(billCreate).not.toHaveBeenCalled();
    expect(notifications.create).not.toHaveBeenCalled();

    // Regression pin: the pre-check must NOT filter on voidedAt — a voided
    // bill still claims its (tenancyId, templateId, period).
    const preCheck = findFirst.mock.calls[0][0] as {
      where: Record<string, unknown>;
    };
    expect(preCheck.where).toEqual({
      tenancyId: 'tenancy-1',
      templateId: 'template-1',
      period: '2026-06',
    });
  });

  it('P2002 race (concurrent run won) → skipped silently, next tenancy still bills', async () => {
    const billCreate = jest
      .fn()
      .mockImplementationOnce(() => Promise.reject(makeP2002())) // tenancy-1 → lost race
      .mockResolvedValueOnce({
        id: 'bill-2',
        description: 'Electricity for June 2026',
        amount: new Prisma.Decimal(450),
      }); // tenancy-2 → success
    const { cron, prisma, notifications } = buildCron(billCreate);
    prisma.billTemplate.findMany.mockResolvedValue([makeTemplate()]);
    prisma.tenancy.findMany.mockResolvedValue([
      makeTenancy('tenancy-1', { userId: 'user-1' }),
      makeTenancy('tenancy-2', { userId: 'user-2' }),
    ]);

    await cron.generateTemplateBills();

    expect(billCreate).toHaveBeenCalledTimes(2);
    // Only the winning create notifies.
    expect(notifications.create).toHaveBeenCalledTimes(1);
  });

  it('two templates in one house → the tenancy fan-out is fetched once and both bill', async () => {
    const billCreate = jest.fn().mockResolvedValue({});
    const { cron, prisma } = buildCron(billCreate);
    prisma.billTemplate.findMany.mockResolvedValue([
      makeTemplate({ id: 'template-1', description: 'Electricity' }),
      makeTemplate({ id: 'template-2', description: 'Water' }),
    ]);
    prisma.tenancy.findMany.mockResolvedValue([makeTenancy('tenancy-1')]);

    await cron.generateTemplateBills();

    expect(prisma.tenancy.findMany).toHaveBeenCalledTimes(1);
    expect(billCreate).toHaveBeenCalledTimes(2);
    const templateIds = billCreate.mock.calls.map(
      (c: [{ data: { templateId: string } }]) => c[0].data.templateId,
    );
    expect(templateIds.sort()).toEqual(['template-1', 'template-2']);
  });

  it('moveOut before the due date → NO bill for that period (ghost-bill guard)', async () => {
    const billCreate = jest.fn();
    const { cron, prisma } = buildCron(billCreate);
    prisma.billTemplate.findMany.mockResolvedValue([makeTemplate()]);
    prisma.tenancy.findMany.mockResolvedValue([
      makeTenancy('tenancy-1', { moveOut: new Date(Date.UTC(2026, 5, 12)) }),
    ]);

    await cron.generateTemplateBills();

    expect(billCreate).not.toHaveBeenCalled();
  });

  it('due date before move-in → NO bill (a mid-month joiner is not billed a past period)', async () => {
    const billCreate = jest.fn();
    const { cron, prisma } = buildCron(billCreate);
    prisma.billTemplate.findMany.mockResolvedValue([makeTemplate()]);
    prisma.tenancy.findMany.mockResolvedValue([
      makeTenancy('tenancy-1', { moveIn: new Date(Date.UTC(2026, 5, 20)) }),
    ]);

    await cron.generateTemplateBills();

    expect(billCreate).not.toHaveBeenCalled();
  });

  it('no active templates → no tenancy reads, no writes', async () => {
    const billCreate = jest.fn();
    const { cron, prisma } = buildCron(billCreate);
    prisma.billTemplate.findMany.mockResolvedValue([]);

    await cron.generateTemplateBills();

    expect(prisma.tenancy.findMany).not.toHaveBeenCalled();
    expect(billCreate).not.toHaveBeenCalled();
  });
});
