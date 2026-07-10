import { ConflictException, ForbiddenException } from '@nestjs/common';
import { Test, TestingModule } from '@nestjs/testing';
import { BillType, PaymentStatus, Prisma, TenancyStatus } from '@prisma/client';
import { PrismaService } from '../prisma/prisma.service';
import { SubscriptionService } from '../subscription/subscription.service';
import { BillsService } from './bills.service';

const OWNER_ID = 'owner-uuid';
const ROOM_ID = 'room-uuid';
const TENANCY_ID = 'tenancy-uuid';

const EXTRA_DTO = {
  description: 'Electricity',
  amount: 450,
  dueDate: '2026-07-05',
};

async function buildService(
  prismaMock: object,
  subscriptionMock: object,
): Promise<BillsService> {
  const module: TestingModule = await Test.createTestingModule({
    providers: [
      BillsService,
      { provide: PrismaService, useValue: prismaMock },
      { provide: SubscriptionService, useValue: subscriptionMock },
    ],
  }).compile();
  return module.get<BillsService>(BillsService);
}

describe('BillsService.createExtra() write-guard wiring', () => {
  it('calls assertRoomUnlocked with the tenancy roomId before creating', async () => {
    const prisma = {
      tenancy: {
        findFirst: jest.fn().mockResolvedValue({
          id: TENANCY_ID,
          roomId: ROOM_ID,
          status: TenancyStatus.ACTIVE,
        }),
      },
      bill: {
        create: jest.fn().mockResolvedValue({
          id: 'bill',
          amount: new Prisma.Decimal(450),
          dueDate: new Date(),
        }),
      },
    };
    const subscription = {
      assertRoomUnlocked: jest.fn().mockResolvedValue(undefined),
    };
    const svc = await buildService(prisma, subscription);
    await svc.createExtra(OWNER_ID, TENANCY_ID, EXTRA_DTO);
    expect(subscription.assertRoomUnlocked).toHaveBeenCalledWith(ROOM_ID);
    expect(prisma.bill.create).toHaveBeenCalled();
  });

  it('locked room → throws and never creates a bill', async () => {
    const prisma = {
      tenancy: {
        findFirst: jest.fn().mockResolvedValue({
          id: TENANCY_ID,
          roomId: ROOM_ID,
          status: TenancyStatus.ACTIVE,
        }),
      },
      bill: { create: jest.fn() },
    };
    const subscription = {
      assertRoomUnlocked: jest
        .fn()
        .mockRejectedValue(new ForbiddenException('locked')),
    };
    const svc = await buildService(prisma, subscription);
    await expect(
      svc.createExtra(OWNER_ID, TENANCY_ID, EXTRA_DTO),
    ).rejects.toThrow(ForbiddenException);
    expect(prisma.bill.create).not.toHaveBeenCalled();
  });

  it('listForTenancy() is EXEMPT (read) — does NOT call assertRoomUnlocked', async () => {
    const prisma = {
      tenancy: {
        findFirst: jest
          .fn()
          .mockResolvedValue({ id: TENANCY_ID, roomId: ROOM_ID }),
      },
      bill: { findMany: jest.fn().mockResolvedValue([]) },
    };
    const subscription = { assertRoomUnlocked: jest.fn() };
    const svc = await buildService(prisma, subscription);
    await svc.listForTenancy(OWNER_ID, TENANCY_ID);
    expect(subscription.assertRoomUnlocked).not.toHaveBeenCalled();
  });
});

describe('BillsService.listForOwner()', () => {
  it('includes ARCHIVED tenancies (moved-out debtors) and carries tenancy.status', async () => {
    const findMany = jest.fn().mockResolvedValue([]);
    const svc = await buildService({ bill: { findMany } }, {});

    await svc.listForOwner(OWNER_ID);

    const arg = findMany.mock.calls[0][0] as {
      where: { tenancy: Record<string, unknown> };
      include: { tenancy: { select: Record<string, unknown> } };
    };
    // No tenancy.status filter: a moved-out tenant's unpaid bills are
    // collections targets and must stay on the owner's radar.
    expect(arg.where.tenancy).toEqual({ room: { house: { ownerId: OWNER_ID } } });
    // The app labels moved-out debtors from tenancy.status in the payload.
    expect(arg.include.tenancy.select.status).toBe(true);
  });

  it('applies from/to as an inclusive dueDate range', async () => {
    const findMany = jest.fn().mockResolvedValue([]);
    const svc = await buildService({ bill: { findMany } }, {});

    await svc.listForOwner(OWNER_ID, { from: '2026-07-01', to: '2026-07-31' });

    const arg = findMany.mock.calls[0][0] as {
      where: { dueDate: { gte: Date; lte: Date } };
    };
    expect(arg.where.dueDate).toEqual({
      gte: new Date('2026-07-01'),
      lte: new Date('2026-07-31'),
    });
  });

  it('supports an open-ended range (from only) without a lte bound', async () => {
    const findMany = jest.fn().mockResolvedValue([]);
    const svc = await buildService({ bill: { findMany } }, {});

    await svc.listForOwner(OWNER_ID, { from: '2026-07-01' });

    const arg = findMany.mock.calls[0][0] as {
      where: { dueDate: Record<string, Date> };
    };
    expect(arg.where.dueDate).toEqual({ gte: new Date('2026-07-01') });
  });

  it('houseId narrows the room scope while ownerId stays in the same where (IDOR-safe)', async () => {
    const findMany = jest.fn().mockResolvedValue([]);
    const svc = await buildService({ bill: { findMany } }, {});

    await svc.listForOwner(OWNER_ID, { houseId: 'house-uuid' });

    const arg = findMany.mock.calls[0][0] as {
      where: { tenancy: Record<string, unknown>; dueDate?: unknown };
    };
    // A foreign houseId can only intersect to nothing — never widen access.
    expect(arg.where.tenancy).toEqual({
      room: { houseId: 'house-uuid', house: { ownerId: OWNER_ID } },
    });
    expect(arg.where.dueDate).toBeUndefined();
  });
});

describe('BillsService list pagination', () => {
  // Rows must survive withDerivedStatus: amount + dueDate + payments needed.
  // Far-future due date keeps unpaid rows UNPAID (not OVERDUE).
  const FUTURE = new Date('2100-01-01');
  const unpaidRow = (id: string) => ({
    id,
    amount: new Prisma.Decimal(100),
    dueDate: FUTURE,
    payments: [],
  });
  const paidRow = (id: string) => ({
    id,
    amount: new Prisma.Decimal(100),
    dueDate: FUTURE,
    payments: [
      { status: PaymentStatus.ACCEPTED, amount: new Prisma.Decimal(100) },
    ],
  });
  const argOf = (findMany: jest.Mock, call = 0) =>
    findMany.mock.calls[call][0] as Prisma.BillFindManyArgs;

  it('listForOwner defaults to a page size of 20, over-fetching one row to detect more', async () => {
    const findMany = jest
      .fn()
      .mockResolvedValue([unpaidRow('a'), unpaidRow('b')]);
    const svc = await buildService({ bill: { findMany } }, {});

    const result = await svc.listForOwner(OWNER_ID, {});

    const arg = argOf(findMany);
    expect(arg.take).toBe(21); // limit (20) + 1 sentinel
    expect(arg.orderBy).toEqual([{ dueDate: 'desc' }, { id: 'desc' }]);
    expect(arg.skip).toBeUndefined();
    expect(arg.cursor).toBeUndefined();
    expect(findMany).toHaveBeenCalledTimes(1); // unfiltered: one exact fetch
    // Two rows, fewer than the page size → no further page.
    expect(result.items).toHaveLength(2);
    expect(result.nextCursor).toBeNull();
  });

  it('listForOwner honors a custom limit and returns nextCursor when more rows exist', async () => {
    // limit 2 → take 3; three rows back means a third page item exists.
    const findMany = jest
      .fn()
      .mockResolvedValue([unpaidRow('a'), unpaidRow('b'), unpaidRow('c')]);
    const svc = await buildService({ bill: { findMany } }, {});

    const result = await svc.listForOwner(OWNER_ID, { limit: 2 });

    expect(argOf(findMany).take).toBe(3);
    expect(result.items.map((b) => b.id)).toEqual(['a', 'b']);
    expect(result.nextCursor).toBe('b'); // last returned id, not the sentinel
  });

  it('listForOwner clamps an over-max limit to 100', async () => {
    const findMany = jest.fn().mockResolvedValue([]);
    const svc = await buildService({ bill: { findMany } }, {});

    await svc.listForOwner(OWNER_ID, { limit: 9999 });

    expect(argOf(findMany).take).toBe(101); // 100 + 1
  });

  it('listForOwner advances past a cursor (cursor + skip:1) for the next page', async () => {
    const findMany = jest
      .fn()
      .mockResolvedValue([unpaidRow('c'), unpaidRow('d')]);
    const svc = await buildService({ bill: { findMany } }, {});

    await svc.listForOwner(OWNER_ID, { limit: 2, cursor: 'b' });

    const arg = argOf(findMany);
    expect(arg.cursor).toEqual({ id: 'b' });
    expect(arg.skip).toBe(1); // skip the cursor row itself
  });

  it('listForOwner with a derived-status filter scans further batches until a full page matches', async () => {
    // limit 2 → take 3 per batch. Batch 1 has only two PAID among three rows
    // (a full batch, so more rows may exist); the loop must fetch batch 2 —
    // resuming from the last RAW row 'c' — to find the sentinel match.
    const findMany = jest
      .fn()
      .mockResolvedValueOnce([paidRow('a'), unpaidRow('b'), paidRow('c')])
      .mockResolvedValueOnce([paidRow('d')]); // short batch: stream exhausted
    const svc = await buildService({ bill: { findMany } }, {});

    const result = await svc.listForOwner(OWNER_ID, {
      limit: 2,
      status: 'PAID',
    });

    expect(findMany).toHaveBeenCalledTimes(2);
    // The scan cursor is the last raw row of batch 1, not the last match.
    expect(argOf(findMany, 1).cursor).toEqual({ id: 'c' });
    expect(argOf(findMany, 1).skip).toBe(1);
    // The where (ownership scope) is identical across batches.
    expect(argOf(findMany, 1).where).toEqual(argOf(findMany, 0).where);
    // Three matches (a, c, d) against limit 2 → page [a, c], resume at 'c'.
    expect(result.items.map((b) => b.id)).toEqual(['a', 'c']);
    expect(result.items.every((b) => b.status === 'PAID')).toBe(true);
    expect(result.nextCursor).toBe('c');
  });

  it('listForOwner status filter stops on a short batch and reports no further page', async () => {
    const findMany = jest
      .fn()
      .mockResolvedValue([paidRow('a'), unpaidRow('b')]); // short: 2 < take 3
    const svc = await buildService({ bill: { findMany } }, {});

    const result = await svc.listForOwner(OWNER_ID, {
      limit: 2,
      status: 'PAID',
    });

    expect(findMany).toHaveBeenCalledTimes(1);
    expect(result.items.map((b) => b.id)).toEqual(['a']);
    expect(result.nextCursor).toBeNull();
  });

  it('listForOwner still composes from/to/houseId into the where when paginating', async () => {
    const findMany = jest.fn().mockResolvedValue([]);
    const svc = await buildService({ bill: { findMany } }, {});

    await svc.listForOwner(OWNER_ID, {
      limit: 5,
      from: '2026-07-01',
      houseId: 'house-uuid',
    });

    const arg = argOf(findMany);
    expect(arg.take).toBe(6);
    expect(arg.where!.dueDate).toEqual({ gte: new Date('2026-07-01') });
    expect(arg.where!.tenancy).toEqual({
      room: { houseId: 'house-uuid', house: { ownerId: OWNER_ID } },
    });
  });

  it('myBills paginates the same way and keeps the derived status on items', async () => {
    const findMany = jest
      .fn()
      .mockResolvedValue([paidRow('a'), unpaidRow('b'), paidRow('c')]);
    const svc = await buildService({ bill: { findMany } }, {});

    const result = await svc.myBills('tenant-user', { limit: 2 });

    const arg = argOf(findMany);
    expect(arg.where).toEqual({
      voidedAt: null,
      tenancy: { userId: 'tenant-user' },
    });
    expect(arg.orderBy).toEqual([{ dueDate: 'desc' }, { id: 'desc' }]);
    expect(arg.take).toBe(3);
    expect(result.items.map((b) => b.id)).toEqual(['a', 'b']);
    expect(result.items.map((b) => b.status)).toEqual(['PAID', 'UNPAID']);
    expect(result.nextCursor).toBe('b');
  });

  it('myBills defaults to page size 20 and passes the cursor through', async () => {
    const findMany = jest.fn().mockResolvedValue([]);
    const svc = await buildService({ bill: { findMany } }, {});

    const result = await svc.myBills('tenant-user', { cursor: 'x' });

    const arg = argOf(findMany);
    expect(arg.take).toBe(21);
    expect(arg.cursor).toEqual({ id: 'x' });
    expect(arg.skip).toBe(1);
    expect(result.items).toEqual([]);
    expect(result.nextCursor).toBeNull();
  });
});

describe('BillsService.voidBill()', () => {
  const BILL_ID = 'bill-uuid';
  const TENANT_USER = 'tenant-user-uuid';

  function voidPrisma(opts: {
    found?: unknown;
    updatedCount?: number;
    pending?: { id: string; amount: Prisma.Decimal }[];
  }) {
    const tx = {
      bill: {
        updateMany: jest
          .fn()
          .mockResolvedValue({ count: opts.updatedCount ?? 1 }),
        findUniqueOrThrow: jest
          .fn()
          .mockResolvedValue({ id: BILL_ID, voidedAt: new Date() }),
      },
      paymentSubmission: {
        findMany: jest.fn().mockResolvedValue(opts.pending ?? []),
        updateMany: jest.fn().mockResolvedValue({ count: 1 }),
      },
      notification: { createMany: jest.fn().mockResolvedValue({ count: 1 }) },
      auditLog: { create: jest.fn().mockResolvedValue({}) },
    };
    const prisma = {
      bill: {
        findFirst: jest.fn().mockResolvedValue(
          opts.found === undefined
            ? {
                id: BILL_ID,
                description: 'Rent — June 2026',
                voidedAt: null,
                tenancy: { userId: TENANT_USER },
              }
            : opts.found,
        ),
      },
      $transaction: jest.fn((cb: (t: typeof tx) => unknown) => cb(tx)),
    };
    return { prisma, tx };
  }

  it('voids conditionally inside the transaction and auto-rejects pending payments once', async () => {
    const { prisma, tx } = voidPrisma({
      pending: [{ id: 'p1', amount: new Prisma.Decimal(500) }],
    });
    const svc = await buildService(prisma, {});

    await svc.voidBill(OWNER_ID, BILL_ID, { reason: 'wrong amount' });

    // The transition is guarded on voidedAt: null INSIDE the transaction.
    expect(tx.bill.updateMany).toHaveBeenCalledWith({
      where: { id: BILL_ID, voidedAt: null },
      data: expect.objectContaining({ voidReason: 'wrong amount' }),
    });
    expect(tx.paymentSubmission.updateMany).toHaveBeenCalledWith(
      expect.objectContaining({
        where: { billId: BILL_ID, status: PaymentStatus.PENDING },
      }),
    );
    const notifData = (
      tx.notification.createMany.mock.calls[0][0] as {
        data: { userId: string; type: string }[];
      }
    ).data;
    expect(notifData).toEqual([
      expect.objectContaining({ userId: TENANT_USER, type: 'PAYMENT_DECIDED' }),
    ]);
    // Audit row written INSIDE the void transaction, with actor + reason.
    expect(tx.auditLog.create).toHaveBeenCalledWith({
      data: {
        actorId: OWNER_ID,
        action: 'VOID_BILL',
        targetType: 'Bill',
        targetId: BILL_ID,
        metadata: { reason: 'wrong amount' },
      },
    });
  });

  it('concurrent void race: updateMany count 0 → 409 and NO notifications', async () => {
    // The pre-check read voidedAt: null, but another void committed first.
    const { prisma, tx } = voidPrisma({ updatedCount: 0 });
    const svc = await buildService(prisma, {});

    await expect(
      svc.voidBill(OWNER_ID, BILL_ID, { reason: 'dup' }),
    ).rejects.toThrow('This bill is already voided');
    expect(tx.paymentSubmission.updateMany).not.toHaveBeenCalled();
    expect(tx.notification.createMany).not.toHaveBeenCalled();
    // The losing void writes no audit row either.
    expect(tx.auditLog.create).not.toHaveBeenCalled();
  });

  it('already-voided bill 409s on the fast path without opening a transaction', async () => {
    const { prisma } = voidPrisma({
      found: {
        id: BILL_ID,
        description: 'x',
        voidedAt: new Date(),
        tenancy: { userId: null },
      },
    });
    const svc = await buildService(prisma, {});

    await expect(
      svc.voidBill(OWNER_ID, BILL_ID, { reason: 'again' }),
    ).rejects.toThrow(ConflictException);
    expect(prisma.$transaction).not.toHaveBeenCalled();
  });

  it('joins a caller-provided transaction instead of opening its own', async () => {
    const { prisma, tx } = voidPrisma({});
    const svc = await buildService(prisma, {});

    await svc.voidBill(
      OWNER_ID,
      BILL_ID,
      { reason: 'order cancelled' },
      tx as unknown as Prisma.TransactionClient,
    );

    expect(prisma.$transaction).not.toHaveBeenCalled();
    expect(tx.bill.updateMany).toHaveBeenCalled();
  });
});

describe('BillsService.createOrderBill', () => {
  it('creates an ORDER bill linked to the order, due today', async () => {
    const create = jest.fn().mockResolvedValue({ id: 'bill-1' });
    const svc = new BillsService(
      { bill: { create } } as unknown as PrismaService,
      {} as SubscriptionService,
    );

    await svc.createOrderBill(
      'tenancy-1',
      'order-1',
      'Order #order-1',
      new Prisma.Decimal(220),
    );

    const arg = create.mock.calls[0][0].data;
    expect(arg.type).toBe(BillType.ORDER);
    expect(arg.tenancyId).toBe('tenancy-1');
    expect(arg.orderId).toBe('order-1');
    expect(arg.amount).toEqual(new Prisma.Decimal(220));
    expect(arg.dueDate).toBeInstanceOf(Date);
  });

  it('uses the provided tx client instead of this.prisma when passed', async () => {
    // Simulate service with its own prisma that has a bill.create
    const servicePrismaCreate = jest.fn();
    const svc = new BillsService(
      { bill: { create: servicePrismaCreate } } as unknown as PrismaService,
      {} as SubscriptionService,
    );

    // Separate tx mock — should be the one called
    const txCreate = jest.fn().mockResolvedValue({ id: 'bill-tx' });
    const tx = {
      bill: { create: txCreate },
    } as unknown as Prisma.TransactionClient;

    await svc.createOrderBill(
      'tenancy-1',
      'order-1',
      'Order #order-1',
      new Prisma.Decimal(220),
      tx,
    );

    // tx.bill.create must have been used — not this.prisma.bill.create
    expect(txCreate).toHaveBeenCalledTimes(1);
    expect(servicePrismaCreate).not.toHaveBeenCalled();

    const arg = txCreate.mock.calls[0][0].data;
    expect(arg.type).toBe(BillType.ORDER);
    expect(arg.amount).toEqual(new Prisma.Decimal(220));
  });
});
