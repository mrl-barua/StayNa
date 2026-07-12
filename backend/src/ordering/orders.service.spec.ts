// orders.service.spec.ts
import {
  BadRequestException,
  ConflictException,
  ForbiddenException,
  NotFoundException,
} from '@nestjs/common';
import { OrderStatus, Prisma, Role } from '@prisma/client';
import { PrismaService } from '../prisma/prisma.service';
import { BillsService } from '../bills/bills.service';
import { NotificationsService } from '../notifications/notifications.service';
import { CatalogService } from './catalog.service';
import { OrdersService } from './orders.service';

const D = (v: number) => new Prisma.Decimal(v);
const TENANT = { id: 'user-1', role: Role.TENANT };

function build(
  prisma: object,
  overrides: Partial<{
    assertOwnerPro: jest.Mock;
    createOrderBill: jest.Mock;
    voidBill: jest.Mock;
    notify: jest.Mock;
  }> = {},
) {
  const catalog = {
    assertOwnerPro:
      overrides.assertOwnerPro ?? jest.fn().mockResolvedValue(undefined),
  };
  const bills = {
    createOrderBill:
      overrides.createOrderBill ??
      jest.fn().mockResolvedValue({ id: 'bill-1' }),
    voidBill:
      overrides.voidBill ?? jest.fn().mockResolvedValue({ id: 'bill-1' }),
  };
  const notifications = {
    create: overrides.notify ?? jest.fn().mockResolvedValue({}),
  };
  return new OrdersService(
    prisma as PrismaService,
    catalog as unknown as CatalogService,
    bills as unknown as BillsService,
    notifications as unknown as NotificationsService,
  );
}

describe('OrdersService.placeOrder', () => {
  const tenancy = {
    id: 'tenancy-1',
    userId: 'user-1',
    status: 'ACTIVE',
    room: {
      house: { id: 'house-1', ownerId: 'owner-1', orderingEnabled: true },
    },
  };
  const items = [
    {
      id: 'i1',
      houseId: 'house-1',
      name: 'Water',
      price: D(50),
      available: true,
      archivedAt: null,
      stockCount: null,
    },
    {
      id: 'i2',
      houseId: 'house-1',
      name: 'Pancit',
      price: D(120),
      available: true,
      archivedAt: null,
      stockCount: null,
    },
  ];

  it('snapshots price/name and computes line + order totals', async () => {
    const create = jest.fn().mockResolvedValue({ id: 'order-1' });
    const tx = { order: { create } };
    const prisma = {
      tenancy: { findFirst: jest.fn().mockResolvedValue(tenancy) },
      catalogItem: { findMany: jest.fn().mockResolvedValue(items) },
      order: { create },
      $transaction: jest.fn((fn: (t: typeof tx) => Promise<unknown>) =>
        fn(tx),
      ),
    };
    const svc = build(prisma);

    await svc.placeOrder(TENANT, 'tenancy-1', {
      lines: [
        { catalogItemId: 'i1', quantity: 2 },
        { catalogItemId: 'i2', quantity: 1 },
      ],
    });

    const linesData = create.mock.calls[0][0].data.lines.create;
    expect(linesData).toEqual([
      {
        catalogItemId: 'i1',
        nameSnapshot: 'Water',
        unitPriceSnapshot: D(50),
        quantity: 2,
        lineTotal: D(100),
      },
      {
        catalogItemId: 'i2',
        nameSnapshot: 'Pancit',
        unitPriceSnapshot: D(120),
        quantity: 1,
        lineTotal: D(120),
      },
    ]);
  });

  it('rejects when lines is empty — at least one item required', async () => {
    const svc = build({});
    await expect(
      svc.placeOrder(TENANT, 'tenancy-1', { lines: [] }),
    ).rejects.toThrow(BadRequestException);
  });

  it('rejects when the tenancy is ARCHIVED', async () => {
    const prisma = {
      tenancy: {
        findFirst: jest.fn().mockResolvedValue({
          ...tenancy,
          status: 'ARCHIVED',
        }),
      },
      catalogItem: { findMany: jest.fn() },
      order: { create: jest.fn() },
    };
    const svc = build(prisma);
    await expect(
      svc.placeOrder(TENANT, 'tenancy-1', {
        lines: [{ catalogItemId: 'i1', quantity: 1 }],
      }),
    ).rejects.toThrow(ConflictException);
  });

  it('rejects an order referencing an unavailable/foreign item', async () => {
    const prisma = {
      tenancy: { findFirst: jest.fn().mockResolvedValue(tenancy) },
      catalogItem: { findMany: jest.fn().mockResolvedValue([items[0]]) }, // i2 missing
      order: { create: jest.fn() },
    };
    const svc = build(prisma);
    await expect(
      svc.placeOrder(TENANT, 'tenancy-1', {
        lines: [{ catalogItemId: 'i2', quantity: 1 }],
      }),
    ).rejects.toThrow(BadRequestException);
  });

  it('blocks ordering when the house has ordering disabled', async () => {
    const prisma = {
      tenancy: {
        findFirst: jest.fn().mockResolvedValue({
          ...tenancy,
          room: {
            house: { ...tenancy.room.house, orderingEnabled: false },
          },
        }),
      },
      catalogItem: { findMany: jest.fn() },
      order: { create: jest.fn() },
    };
    const svc = build(prisma);
    await expect(
      svc.placeOrder(TENANT, 'tenancy-1', {
        lines: [{ catalogItemId: 'i1', quantity: 1 }],
      }),
    ).rejects.toThrow(ForbiddenException);
  });

  it('rejects a zero quantity before any $transaction call', async () => {
    const $transaction = jest.fn();
    const prisma = {
      tenancy: { findFirst: jest.fn().mockResolvedValue(tenancy) },
      catalogItem: { findMany: jest.fn().mockResolvedValue(items) },
      order: { create: jest.fn() },
      $transaction,
    };
    const svc = build(prisma);
    await expect(
      svc.placeOrder(TENANT, 'tenancy-1', {
        lines: [{ catalogItemId: 'i1', quantity: 0 }],
      }),
    ).rejects.toThrow(BadRequestException);
    expect($transaction).not.toHaveBeenCalled();
  });

  it('rejects a non-integer quantity before any $transaction call', async () => {
    const $transaction = jest.fn();
    const prisma = {
      tenancy: { findFirst: jest.fn().mockResolvedValue(tenancy) },
      catalogItem: { findMany: jest.fn().mockResolvedValue(items) },
      order: { create: jest.fn() },
      $transaction,
    };
    const svc = build(prisma);
    await expect(
      svc.placeOrder(TENANT, 'tenancy-1', {
        lines: [{ catalogItemId: 'i1', quantity: 1.5 }],
      }),
    ).rejects.toThrow(BadRequestException);
    expect($transaction).not.toHaveBeenCalled();
  });

  it('rolls back the whole order when a tracked item runs out of stock mid-transaction', async () => {
    const trackedItems = [
      { ...items[0], stockCount: 1 }, // only 1 left
      { ...items[1], stockCount: null },
    ];
    const orderCreate = jest.fn();
    const tx = {
      catalogItem: {
        updateMany: jest.fn().mockResolvedValue({ count: 0 }), // race lost
      },
      order: { create: orderCreate },
    };
    const prisma = {
      tenancy: { findFirst: jest.fn().mockResolvedValue(tenancy) },
      catalogItem: { findMany: jest.fn().mockResolvedValue(trackedItems) },
      order: { create: orderCreate },
      $transaction: jest.fn((fn: (t: typeof tx) => Promise<unknown>) =>
        fn(tx),
      ),
    };
    const svc = build(prisma);
    await expect(
      svc.placeOrder(TENANT, 'tenancy-1', {
        lines: [{ catalogItemId: 'i1', quantity: 2 }],
      }),
    ).rejects.toThrow(ConflictException);
    expect(orderCreate).not.toHaveBeenCalled();
  });
});

describe('OrdersService.confirm', () => {
  const order = {
    id: 'order-1',
    status: OrderStatus.PENDING,
    tenancyId: 'tenancy-1',
    lines: [{ lineTotal: D(100) }, { lineTotal: D(120) }],
    tenancy: { userId: 'user-1' },
  };

  it('confirms a PENDING order, creates the ORDER bill for the summed total, notifies', async () => {
    const update = jest
      .fn()
      .mockResolvedValue({ id: 'order-1', status: OrderStatus.CONFIRMED });
    const createOrderBill = jest.fn().mockResolvedValue({ id: 'bill-1' });
    const notify = jest.fn().mockResolvedValue({});
    const prisma = {
      order: { findFirst: jest.fn().mockResolvedValue(order), update },
      $transaction: (fn: (tx: object) => Promise<unknown>) =>
        fn({ order: { update } }),
    };
    const svc = build(prisma, { createOrderBill, notify });

    await svc.confirm('owner-1', 'order-1');

    expect(createOrderBill).toHaveBeenCalledWith(
      'tenancy-1',
      'order-1',
      expect.any(String),
      D(220),
      expect.anything(), // tx — the transaction client threaded from $transaction
    );
    expect(notify).toHaveBeenCalledWith(
      expect.objectContaining({ type: 'ORDER_CONFIRMED' }),
    );
  });

  it('rejects confirming a non-PENDING order', async () => {
    const prisma = {
      order: {
        findFirst: jest
          .fn()
          .mockResolvedValue({ ...order, status: OrderStatus.CONFIRMED }),
      },
      $transaction: (fn: (tx: object) => Promise<unknown>) =>
        fn({ order: { update: jest.fn() } }),
    };
    const svc = build(prisma);
    await expect(svc.confirm('owner-1', 'order-1')).rejects.toThrow(/pending/i);
  });
});

describe('OrdersService.decline', () => {
  const order = {
    id: 'order-1',
    status: OrderStatus.PENDING,
    tenancyId: 'tenancy-1',
    lines: [],
    tenancy: { userId: 'user-1' },
  };

  it('declines a PENDING order and notifies the tenant', async () => {
    const updateMany = jest.fn().mockResolvedValue({ count: 1 });
    const findUniqueOrThrow = jest
      .fn()
      .mockResolvedValue({ id: 'order-1', status: OrderStatus.DECLINED });
    const notify = jest.fn().mockResolvedValue({});
    const createOrderBill = jest.fn().mockResolvedValue({ id: 'bill-1' });
    const tx = { order: { updateMany, findUniqueOrThrow } };
    const prisma = {
      order: { findFirst: jest.fn().mockResolvedValue(order) },
      $transaction: jest.fn((fn: (t: typeof tx) => Promise<unknown>) =>
        fn(tx),
      ),
    };
    const svc = build(prisma, { notify, createOrderBill });

    await svc.decline('owner-1', 'order-1', 'Out of stock');

    expect(updateMany).toHaveBeenCalledWith(
      expect.objectContaining({
        where: { id: 'order-1', status: OrderStatus.PENDING },
        data: {
          status: OrderStatus.DECLINED,
          declineReason: 'Out of stock',
        },
      }),
    );
    expect(notify).toHaveBeenCalledWith(
      expect.objectContaining({ type: 'ORDER_DECLINED' }),
    );
    // decline must never create a bill
    expect(createOrderBill).not.toHaveBeenCalled();
  });

  it('rejects declining a non-PENDING order', async () => {
    const createOrderBill = jest.fn().mockResolvedValue({ id: 'bill-1' });
    const prisma = {
      order: {
        findFirst: jest
          .fn()
          .mockResolvedValue({ ...order, status: OrderStatus.DECLINED }),
        update: jest.fn(),
      },
    };
    const svc = build(prisma, { createOrderBill });
    await expect(svc.decline('owner-1', 'order-1')).rejects.toThrow(/pending/i);
    // decline must never create a bill — even when it throws
    expect(createOrderBill).not.toHaveBeenCalled();
  });

  it('a race that loses the PENDING → DECLINED flip throws and never restocks', async () => {
    const orderWithLines = {
      ...order,
      lines: [{ catalogItemId: 'i1', quantity: 2 }],
    };
    const restockUpdateMany = jest.fn();
    const tx = {
      order: { updateMany: jest.fn().mockResolvedValue({ count: 0 }) },
      catalogItem: { updateMany: restockUpdateMany },
    };
    const prisma = {
      order: { findFirst: jest.fn().mockResolvedValue(orderWithLines) },
      $transaction: jest.fn((fn: (t: typeof tx) => Promise<unknown>) =>
        fn(tx),
      ),
    };
    const svc = build(prisma);
    await expect(svc.decline('owner-1', 'order-1')).rejects.toThrow(
      'This order has already been decided.',
    );
    expect(restockUpdateMany).not.toHaveBeenCalled();
  });
});

describe('OrdersService.fulfill', () => {
  it('moves a CONFIRMED order to FULFILLED and notifies the tenant', async () => {
    const update = jest
      .fn()
      .mockResolvedValue({ id: 'order-1', status: OrderStatus.FULFILLED });
    const notify = jest.fn().mockResolvedValue({});
    const prisma = {
      order: {
        findFirst: jest.fn().mockResolvedValue({
          id: 'order-1',
          status: OrderStatus.CONFIRMED,
          tenancy: { userId: 'user-1' },
          lines: [],
        }),
        update,
      },
    };
    const svc = build(prisma, { notify });
    await svc.fulfill('owner-1', 'order-1');
    expect(update).toHaveBeenCalledWith(
      expect.objectContaining({ data: { status: OrderStatus.FULFILLED } }),
    );
    expect(notify).toHaveBeenCalledWith(
      expect.objectContaining({ type: 'ORDER_FULFILLED' }),
    );
  });

  it('rejects fulfilling a non-CONFIRMED order', async () => {
    const prisma = {
      order: {
        findFirst: jest.fn().mockResolvedValue({
          id: 'order-1',
          status: OrderStatus.PENDING,
          tenancy: { userId: 'u' },
          lines: [],
        }),
        update: jest.fn(),
      },
    };
    const svc = build(prisma);
    await expect(svc.fulfill('owner-1', 'order-1')).rejects.toThrow(
      /confirmed/i,
    );
  });
});

// The first `findMany` argument, typed so assertions on take/cursor/orderBy
// stay safe (the bare mock-call tuple is `any`).
const orderFindManyArg = (findMany: jest.Mock): Prisma.OrderFindManyArgs => {
  const calls = findMany.mock.calls as Prisma.OrderFindManyArgs[][];
  return calls[0][0];
};

describe('OrdersService.listForTenancy', () => {
  function buildList(rows: { id: string }[]) {
    const findMany = jest.fn().mockResolvedValue(rows);
    const prisma = {
      tenancy: {
        findFirst: jest.fn().mockResolvedValue({ id: 'tenancy-1' }),
      },
      order: { findMany },
    };
    return { svc: build(prisma), findMany };
  }

  it('returns the { items, nextCursor } envelope scoped to an owned tenancy', async () => {
    const { svc, findMany } = buildList([{ id: 'order-1' }]);
    const result = await svc.listForTenancy(TENANT, 'tenancy-1');
    expect(result.items).toEqual([{ id: 'order-1' }]);
    expect(result.nextCursor).toBeNull(); // one row < page size → last page
    expect(findMany).toHaveBeenCalledWith(
      expect.objectContaining({ where: { tenancyId: 'tenancy-1' } }),
    );
  });

  it('defaults to a page size of 20, over-fetching one row to detect more', async () => {
    const { svc, findMany } = buildList([]);
    await svc.listForTenancy(TENANT, 'tenancy-1');
    const arg = orderFindManyArg(findMany);
    expect(arg.take).toBe(21); // limit (20) + 1 sentinel
    expect(arg.orderBy).toEqual([{ createdAt: 'desc' }, { id: 'desc' }]);
    expect(arg.cursor).toBeUndefined();
    expect(arg.skip).toBeUndefined();
  });

  it('honors a custom limit and returns nextCursor when more rows exist', async () => {
    // limit 2 → take 3; three rows back means a third page item exists.
    const { svc, findMany } = buildList([
      { id: 'a' },
      { id: 'b' },
      { id: 'c' },
    ]);
    const result = await svc.listForTenancy(TENANT, 'tenancy-1', { limit: 2 });
    expect(orderFindManyArg(findMany).take).toBe(3);
    expect(result.items.map((o) => o.id)).toEqual(['a', 'b']);
    expect(result.nextCursor).toBe('b'); // last returned id, not the sentinel
  });

  it('advances past a cursor (cursor + skip:1) and clamps an over-max limit', async () => {
    const { svc, findMany } = buildList([]);
    await svc.listForTenancy(TENANT, 'tenancy-1', {
      limit: 9999,
      cursor: 'b',
    });
    const arg = orderFindManyArg(findMany);
    expect(arg.take).toBe(101); // 100 + 1
    expect(arg.cursor).toEqual({ id: 'b' });
    expect(arg.skip).toBe(1); // skip the cursor row itself
  });

  it('404s when the tenancy does not belong to the user (foreign tenancy)', async () => {
    const prisma = {
      tenancy: { findFirst: jest.fn().mockResolvedValue(null) },
      order: { findMany: jest.fn() },
    };
    const svc = build(prisma);
    await expect(svc.listForTenancy(TENANT, 'other-tenancy')).rejects.toThrow(
      /tenancy not found/i,
    );
  });
});

describe('OrdersService.refund', () => {
  function buildRefundTx() {
    const updateMany = jest.fn().mockResolvedValue({ count: 1 });
    const findUniqueOrThrow = jest
      .fn()
      .mockResolvedValue({ id: 'order-1', status: OrderStatus.REFUNDED });
    const restockUpdateMany = jest.fn().mockResolvedValue({ count: 1 });
    const auditCreate = jest.fn().mockResolvedValue({});
    const tx = {
      order: { updateMany, findUniqueOrThrow },
      catalogItem: { updateMany: restockUpdateMany },
      auditLog: { create: auditCreate },
    };
    return { tx, updateMany, findUniqueOrThrow, restockUpdateMany, auditCreate };
  }

  function baseOrder(overrides: Partial<Record<string, unknown>> = {}) {
    return {
      id: 'order-1',
      status: OrderStatus.CONFIRMED,
      lines: [{ catalogItemId: 'i1', quantity: 2 }],
      tenancy: { userId: 'user-1' },
      bill: {
        id: 'bill-1',
        amount: D(500),
        voidedAt: null,
        payments: [{ amount: D(200) }],
      },
      ...overrides,
    };
  }

  it('404s when the order does not belong to the owner (IDOR check)', async () => {
    const prisma = { order: { findFirst: jest.fn().mockResolvedValue(null) } };
    const svc = build(prisma);
    await expect(svc.refund('owner-1', 'order-1')).rejects.toThrow(
      NotFoundException,
    );
  });

  it('rejects refunding a PENDING order', async () => {
    const prisma = {
      order: {
        findFirst: jest
          .fn()
          .mockResolvedValue(baseOrder({ status: OrderStatus.PENDING })),
      },
    };
    const svc = build(prisma);
    await expect(svc.refund('owner-1', 'order-1')).rejects.toThrow(
      'A pending order cannot be refunded — cancel or decline it instead.',
    );
  });

  it('rejects refunding a non-CONFIRMED, non-PENDING order (e.g. FULFILLED)', async () => {
    const prisma = {
      order: {
        findFirst: jest
          .fn()
          .mockResolvedValue(baseOrder({ status: OrderStatus.FULFILLED })),
      },
    };
    const svc = build(prisma);
    await expect(svc.refund('owner-1', 'order-1')).rejects.toThrow(
      'Only a confirmed order can be refunded (was FULFILLED).',
    );
  });

  it('rejects refunding a DECLINED order', async () => {
    const prisma = {
      order: {
        findFirst: jest
          .fn()
          .mockResolvedValue(baseOrder({ status: OrderStatus.DECLINED })),
      },
    };
    const svc = build(prisma);
    await expect(svc.refund('owner-1', 'order-1')).rejects.toThrow(
      ConflictException,
    );
  });

  it('happy path, partially paid bill: voids the bill, restocks, audits, notifies with the refund amount', async () => {
    const { tx, updateMany, restockUpdateMany, auditCreate } =
      buildRefundTx();
    const voidBill = jest.fn().mockResolvedValue({ id: 'bill-1' });
    const notify = jest.fn().mockResolvedValue({});
    const prisma = {
      order: { findFirst: jest.fn().mockResolvedValue(baseOrder()) },
      $transaction: jest.fn((fn: (t: typeof tx) => Promise<unknown>) =>
        fn(tx),
      ),
    };
    const svc = build(prisma, { voidBill, notify });

    const result = await svc.refund('owner-1', 'order-1');

    expect(updateMany).toHaveBeenCalledWith(
      expect.objectContaining({
        where: { id: 'order-1', status: OrderStatus.CONFIRMED },
        data: { status: OrderStatus.REFUNDED },
      }),
    );
    // Bill isn't fully paid (200 < 500) and isn't already voided → void it.
    expect(voidBill).toHaveBeenCalledWith(
      'owner-1',
      'bill-1',
      { reason: 'Order refunded' },
      tx,
    );
    expect(result.refundDue).toBe('200.00');
    expect(auditCreate).toHaveBeenCalledWith(
      expect.objectContaining({
        data: expect.objectContaining({
          actorId: 'owner-1',
          action: 'REFUND_ORDER',
          targetType: 'Order',
          targetId: 'order-1',
        }),
      }),
    );
    expect(restockUpdateMany).toHaveBeenCalled();
    expect(notify).toHaveBeenCalledWith(
      expect.objectContaining({
        type: 'ORDER_REFUNDED',
        userId: 'user-1',
        body: expect.stringContaining('200.00'),
      }),
    );
  });

  it('happy path, fully paid bill: voidBill is NOT called (paid history preserved), order still flips to REFUNDED', async () => {
    const { tx } = buildRefundTx();
    const voidBill = jest.fn();
    const prisma = {
      order: {
        findFirst: jest.fn().mockResolvedValue(
          baseOrder({
            bill: {
              id: 'bill-1',
              amount: D(500),
              voidedAt: null,
              payments: [{ amount: D(500) }],
            },
          }),
        ),
      },
      $transaction: jest.fn((fn: (t: typeof tx) => Promise<unknown>) =>
        fn(tx),
      ),
    };
    const svc = build(prisma, { voidBill });

    const result = await svc.refund('owner-1', 'order-1');

    expect(voidBill).not.toHaveBeenCalled();
    expect(result.refundDue).toBe('500.00');
  });

  it('order.bill is null (refunded before a bill ever existed): voidBill not called, refundDue is 0.00', async () => {
    const { tx } = buildRefundTx();
    const voidBill = jest.fn();
    const prisma = {
      order: {
        findFirst: jest
          .fn()
          .mockResolvedValue(baseOrder({ bill: null })),
      },
      $transaction: jest.fn((fn: (t: typeof tx) => Promise<unknown>) =>
        fn(tx),
      ),
    };
    const svc = build(prisma, { voidBill });

    const result = await svc.refund('owner-1', 'order-1');

    expect(voidBill).not.toHaveBeenCalled();
    expect(result.refundDue).toBe('0.00');
  });

  it('concurrent-decision race: updateMany count 0 → ConflictException, nothing else happens', async () => {
    const voidBill = jest.fn();
    const notify = jest.fn();
    const restockUpdateMany = jest.fn();
    const auditCreate = jest.fn();
    const tx = {
      order: { updateMany: jest.fn().mockResolvedValue({ count: 0 }) },
      catalogItem: { updateMany: restockUpdateMany },
      auditLog: { create: auditCreate },
    };
    const prisma = {
      order: { findFirst: jest.fn().mockResolvedValue(baseOrder()) },
      $transaction: jest.fn((fn: (t: typeof tx) => Promise<unknown>) =>
        fn(tx),
      ),
    };
    const svc = build(prisma, { voidBill, notify });

    await expect(svc.refund('owner-1', 'order-1')).rejects.toThrow(
      'This order has already been decided.',
    );

    expect(voidBill).not.toHaveBeenCalled();
    expect(auditCreate).not.toHaveBeenCalled();
    expect(restockUpdateMany).not.toHaveBeenCalled();
    expect(notify).not.toHaveBeenCalled();
  });

  it('tenancy.userId is null → no notification is sent', async () => {
    const { tx } = buildRefundTx();
    const notify = jest.fn();
    const prisma = {
      order: {
        findFirst: jest
          .fn()
          .mockResolvedValue(baseOrder({ tenancy: { userId: null } })),
      },
      $transaction: jest.fn((fn: (t: typeof tx) => Promise<unknown>) =>
        fn(tx),
      ),
    };
    const svc = build(prisma, { notify });

    await svc.refund('owner-1', 'order-1');

    expect(notify).not.toHaveBeenCalled();
  });

  it('does not void an already-voided bill', async () => {
    const { tx } = buildRefundTx();
    const voidBill = jest.fn();
    const prisma = {
      order: {
        findFirst: jest.fn().mockResolvedValue(
          baseOrder({
            bill: {
              id: 'bill-1',
              amount: D(500),
              voidedAt: new Date(),
              payments: [{ amount: D(200) }],
            },
          }),
        ),
      },
      $transaction: jest.fn((fn: (t: typeof tx) => Promise<unknown>) =>
        fn(tx),
      ),
    };
    const svc = build(prisma, { voidBill });

    await svc.refund('owner-1', 'order-1');

    expect(voidBill).not.toHaveBeenCalled();
  });
});

describe('OrdersService.listForHouse', () => {
  function buildList(rows: { id: string }[]) {
    const findMany = jest.fn().mockResolvedValue(rows);
    return { svc: build({ order: { findMany } }), findMany };
  }

  it('scopes to the owned house and returns the paginated envelope', async () => {
    const { svc, findMany } = buildList([{ id: 'order-1' }]);
    const result = await svc.listForHouse('owner-1', 'house-1');
    expect(result.items).toEqual([{ id: 'order-1' }]);
    expect(result.nextCursor).toBeNull();
    const arg = orderFindManyArg(findMany);
    expect(arg.where).toEqual({
      tenancy: { room: { house: { id: 'house-1', ownerId: 'owner-1' } } },
    });
    expect(arg.take).toBe(21);
    expect(arg.orderBy).toEqual([{ createdAt: 'desc' }, { id: 'desc' }]);
  });

  it('honors limit + cursor and returns nextCursor when more rows exist', async () => {
    const { svc, findMany } = buildList([
      { id: 'c' },
      { id: 'd' },
      { id: 'e' },
    ]);
    const result = await svc.listForHouse('owner-1', 'house-1', {
      limit: 2,
      cursor: 'b',
    });
    const arg = orderFindManyArg(findMany);
    expect(arg.take).toBe(3);
    expect(arg.cursor).toEqual({ id: 'b' });
    expect(arg.skip).toBe(1);
    expect(result.items.map((o) => o.id)).toEqual(['c', 'd']);
    expect(result.nextCursor).toBe('d');
  });
});

describe('OrdersService.cancel', () => {
  const OWNER = { id: 'owner-1', role: Role.OWNER };

  it('lets the tenant cancel their own PENDING order (no bill)', async () => {
    const updateMany = jest.fn().mockResolvedValue({ count: 1 });
    const findUniqueOrThrow = jest
      .fn()
      .mockResolvedValue({ id: 'order-1', status: OrderStatus.CANCELLED });
    const tx = { order: { updateMany, findUniqueOrThrow } };
    const prisma = {
      order: {
        findFirst: jest.fn().mockResolvedValue({
          id: 'order-1',
          status: OrderStatus.PENDING,
          lines: [],
          tenancy: {
            userId: 'user-1',
            room: { house: { ownerId: 'owner-1' } },
          },
          bill: null,
        }),
      },
      $transaction: jest.fn((fn: (t: typeof tx) => Promise<unknown>) =>
        fn(tx),
      ),
    };
    const svc = build(prisma);
    await svc.cancel(TENANT, 'order-1');
    expect(updateMany).toHaveBeenCalledWith(
      expect.objectContaining({
        where: { id: 'order-1', status: OrderStatus.PENDING },
        data: { status: OrderStatus.CANCELLED },
      }),
    );
  });

  it('blocks a tenant cancelling a CONFIRMED order', async () => {
    const prisma = {
      order: {
        findFirst: jest.fn().mockResolvedValue({
          id: 'order-1',
          status: OrderStatus.CONFIRMED,
          tenancy: {
            userId: 'user-1',
            room: { house: { ownerId: 'owner-1' } },
          },
          bill: { id: 'bill-1' },
        }),
        update: jest.fn(),
      },
    };
    const svc = build(prisma);
    await expect(svc.cancel(TENANT, 'order-1')).rejects.toThrow(
      /cannot be cancelled/i,
    );
  });

  it('lets the owner cancel a CONFIRMED order — void + status flip share ONE transaction', async () => {
    const txUpdateMany = jest.fn().mockResolvedValue({ count: 1 });
    const findUniqueOrThrow = jest
      .fn()
      .mockResolvedValue({ id: 'order-1', status: OrderStatus.CANCELLED });
    const tx = { order: { updateMany: txUpdateMany, findUniqueOrThrow } };
    const voidBill = jest.fn().mockResolvedValue({ id: 'bill-1' });
    const outsideUpdate = jest.fn();
    const prisma = {
      order: {
        findFirst: jest.fn().mockResolvedValue({
          id: 'order-1',
          status: OrderStatus.CONFIRMED,
          lines: [],
          tenancy: {
            userId: 'user-1',
            room: { house: { ownerId: 'owner-1' } },
          },
          bill: { id: 'bill-1' },
        }),
        update: outsideUpdate,
      },
      $transaction: jest.fn((fn: (t: typeof tx) => Promise<unknown>) =>
        fn(tx),
      ),
    };
    const svc = build(prisma, { voidBill });
    await svc.cancel(OWNER, 'order-1');

    // voidBill receives the SAME transaction client the order update uses
    // (mirrors confirm + createOrderBill) — atomic or not at all.
    expect(voidBill).toHaveBeenCalledWith(
      'owner-1',
      'bill-1',
      expect.objectContaining({ reason: expect.any(String) }),
      tx,
    );
    expect(txUpdateMany).toHaveBeenCalledWith(
      expect.objectContaining({
        where: { id: 'order-1', status: OrderStatus.CONFIRMED },
        data: { status: OrderStatus.CANCELLED },
      }),
    );
    expect(outsideUpdate).not.toHaveBeenCalled();
  });

  it('owner-cancel: a voidBill failure aborts the transaction — the order is never flipped', async () => {
    const txUpdateMany = jest.fn().mockResolvedValue({ count: 1 });
    const findUniqueOrThrow = jest.fn();
    const tx = { order: { updateMany: txUpdateMany, findUniqueOrThrow } };
    const voidBill = jest.fn().mockRejectedValue(new Error('void failed'));
    const prisma = {
      order: {
        findFirst: jest.fn().mockResolvedValue({
          id: 'order-1',
          status: OrderStatus.CONFIRMED,
          lines: [],
          tenancy: {
            userId: 'user-1',
            room: { house: { ownerId: 'owner-1' } },
          },
          bill: { id: 'bill-1' },
        }),
        update: jest.fn(),
      },
      $transaction: jest.fn((fn: (t: typeof tx) => Promise<unknown>) =>
        fn(tx),
      ),
    };
    const svc = build(prisma, { voidBill });
    await expect(svc.cancel(OWNER, 'order-1')).rejects.toThrow('void failed');
    // The transaction rejects before the final read — nothing ever commits
    // past voidBill's failure (a real Prisma tx would roll back the earlier
    // status flip too).
    expect(findUniqueOrThrow).not.toHaveBeenCalled();
  });

  it('lets the owner cancel their own PENDING order — status CANCELLED, voidBill NOT called', async () => {
    const updateMany = jest.fn().mockResolvedValue({ count: 1 });
    const findUniqueOrThrow = jest
      .fn()
      .mockResolvedValue({ id: 'order-1', status: OrderStatus.CANCELLED });
    const voidBill = jest.fn();
    const tx = { order: { updateMany, findUniqueOrThrow } };
    const prisma = {
      order: {
        findFirst: jest.fn().mockResolvedValue({
          id: 'order-1',
          status: OrderStatus.PENDING,
          lines: [],
          tenancy: {
            userId: 'user-1',
            room: { house: { ownerId: 'owner-1' } },
          },
          bill: null, // no bill yet for a PENDING order
        }),
      },
      $transaction: jest.fn((fn: (t: typeof tx) => Promise<unknown>) =>
        fn(tx),
      ),
    };
    const svc = build(prisma, { voidBill });
    await svc.cancel(OWNER, 'order-1');
    expect(updateMany).toHaveBeenCalledWith(
      expect.objectContaining({
        where: { id: 'order-1', status: OrderStatus.PENDING },
        data: { status: OrderStatus.CANCELLED },
      }),
    );
    // No bill exists for a pending order — voidBill must NOT be called
    expect(voidBill).not.toHaveBeenCalled();
  });

  it('PENDING-order race: updateMany count 0 → ConflictException, no restock', async () => {
    const restockUpdateMany = jest.fn();
    const tx = {
      order: { updateMany: jest.fn().mockResolvedValue({ count: 0 }) },
      catalogItem: { updateMany: restockUpdateMany },
    };
    const prisma = {
      order: {
        findFirst: jest.fn().mockResolvedValue({
          id: 'order-1',
          status: OrderStatus.PENDING,
          lines: [{ catalogItemId: 'i1', quantity: 1 }],
          tenancy: {
            userId: 'user-1',
            room: { house: { ownerId: 'owner-1' } },
          },
          bill: null,
        }),
      },
      $transaction: jest.fn((fn: (t: typeof tx) => Promise<unknown>) =>
        fn(tx),
      ),
    };
    const svc = build(prisma);
    await expect(svc.cancel(TENANT, 'order-1')).rejects.toThrow(
      'This order has already been decided.',
    );
    expect(restockUpdateMany).not.toHaveBeenCalled();
  });

  it('CONFIRMED-order-by-owner race: updateMany count 0 → ConflictException, no voidBill/restock', async () => {
    const voidBill = jest.fn();
    const restockUpdateMany = jest.fn();
    const tx = {
      order: { updateMany: jest.fn().mockResolvedValue({ count: 0 }) },
      catalogItem: { updateMany: restockUpdateMany },
    };
    const prisma = {
      order: {
        findFirst: jest.fn().mockResolvedValue({
          id: 'order-1',
          status: OrderStatus.CONFIRMED,
          lines: [{ catalogItemId: 'i1', quantity: 1 }],
          tenancy: {
            userId: 'user-1',
            room: { house: { ownerId: 'owner-1' } },
          },
          bill: { id: 'bill-1' },
        }),
      },
      $transaction: jest.fn((fn: (t: typeof tx) => Promise<unknown>) =>
        fn(tx),
      ),
    };
    const svc = build(prisma, { voidBill });
    await expect(svc.cancel(OWNER, 'order-1')).rejects.toThrow(
      'This order has already been decided.',
    );
    expect(voidBill).not.toHaveBeenCalled();
    expect(restockUpdateMany).not.toHaveBeenCalled();
  });

  it('cannot be cancelled in current state — e.g. a FULFILLED order', async () => {
    const prisma = {
      order: {
        findFirst: jest.fn().mockResolvedValue({
          id: 'order-1',
          status: OrderStatus.FULFILLED,
          tenancy: {
            userId: 'user-1',
            room: { house: { ownerId: 'owner-1' } },
          },
          bill: { id: 'bill-1' },
        }),
        update: jest.fn(),
      },
    };
    const svc = build(prisma);
    await expect(svc.cancel(OWNER, 'order-1')).rejects.toThrow(
      /cannot be cancelled in its current state/i,
    );
  });
});
