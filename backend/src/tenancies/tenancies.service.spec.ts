import {
  ConflictException,
  ForbiddenException,
  NotFoundException,
} from '@nestjs/common';
import { ConfigService } from '@nestjs/config';
import { Test, TestingModule } from '@nestjs/testing';
import { BillType, Prisma, TenancyStatus } from '@prisma/client';
import { BillsService } from '../bills/bills.service';
import { BrandingService } from '../branding/branding.service';
import { NotificationsService } from '../notifications/notifications.service';
import { PrismaService } from '../prisma/prisma.service';
import { RoomsService } from '../rooms/rooms.service';
import { SubscriptionService } from '../subscription/subscription.service';
import {
  TenanciesService,
  type SettlementSummary,
} from './tenancies.service';

const OWNER_ID = 'owner-uuid';
const ROOM_ID = 'room-uuid';
const TENANCY_ID = 'tenancy-uuid';

const CREATE_DTO = {
  tenantName: 'Juan',
  monthlyRent: 4500,
  dueDay: 5,
  moveIn: '2026-07-01',
};

async function buildService(
  prismaMock: object,
  roomsMock: object,
  subscriptionMock: object,
  billsMock: object = { voidBill: jest.fn() },
  env: Record<string, unknown> = {},
): Promise<TenanciesService> {
  const module: TestingModule = await Test.createTestingModule({
    providers: [
      TenanciesService,
      { provide: PrismaService, useValue: prismaMock },
      { provide: RoomsService, useValue: roomsMock },
      { provide: SubscriptionService, useValue: subscriptionMock },
      {
        provide: BrandingService,
        useValue: { resolveForOwner: jest.fn().mockResolvedValue({}) },
      },
      { provide: BillsService, useValue: billsMock },
      {
        provide: NotificationsService,
        useValue: { create: jest.fn().mockResolvedValue({}) },
      },
      {
        provide: ConfigService,
        useValue: { get: (key: string) => env[key] },
      },
    ],
  }).compile();
  return module.get<TenanciesService>(TenanciesService);
}

function makeP2034(): Prisma.PrismaClientKnownRequestError {
  return new Prisma.PrismaClientKnownRequestError(
    'Transaction failed due to a write conflict or a deadlock',
    { code: 'P2034', clientVersion: 'test' },
  );
}

/**
 * update() now runs (update + optional rent audit) in one transaction; this
 * builds the prisma/tx pair the flow needs. The stored rent is ₱4500.
 */
function buildUpdateMocks() {
  const tx = {
    tenancy: {
      update: jest.fn().mockResolvedValue({ id: TENANCY_ID }),
    },
    auditLog: { create: jest.fn().mockResolvedValue({}) },
  };
  const prisma = {
    tenancy: {
      findFirst: jest.fn().mockResolvedValue({
        id: TENANCY_ID,
        roomId: ROOM_ID,
        status: TenancyStatus.ACTIVE,
        monthlyRent: new Prisma.Decimal(4500),
      }),
    },
    $transaction: jest.fn((cb: (t: typeof tx) => unknown) => cb(tx)),
  };
  const subscription = {
    assertRoomUnlocked: jest.fn().mockResolvedValue(undefined),
  };
  return { prisma, tx, subscription };
}

describe('TenanciesService write-guard wiring', () => {
  it('create() calls assertRoomUnlocked before the transaction', async () => {
    const tx = {
      tenancy: {
        count: jest.fn().mockResolvedValue(0),
        create: jest.fn().mockResolvedValue({ id: TENANCY_ID }),
      },
      guest: { count: jest.fn().mockResolvedValue(0) },
      inviteCode: { create: jest.fn().mockResolvedValue({ id: 'inv' }) },
    };
    const prisma = {
      $transaction: jest.fn((cb: (t: typeof tx) => unknown) => cb(tx)),
    };
    const rooms = {
      assertOwned: jest
        .fn()
        .mockResolvedValue({ id: ROOM_ID, capacity: 2, archivedAt: null, house: { archivedAt: null } }),
    };
    const subscription = {
      assertRoomUnlocked: jest.fn().mockResolvedValue(undefined),
    };
    const svc = await buildService(prisma, rooms, subscription);
    await svc.create(OWNER_ID, ROOM_ID, CREATE_DTO);
    expect(subscription.assertRoomUnlocked).toHaveBeenCalledWith(ROOM_ID);
  });

  it('create() counts active guests toward capacity → "Room is full"', async () => {
    const tx = {
      // 1 tenant + 1 active guest fills a capacity-2 room.
      tenancy: { count: jest.fn().mockResolvedValue(1), create: jest.fn() },
      guest: { count: jest.fn().mockResolvedValue(1) },
      inviteCode: { create: jest.fn() },
    };
    const prisma = {
      $transaction: jest.fn((cb: (t: typeof tx) => unknown) => cb(tx)),
    };
    const rooms = {
      assertOwned: jest
        .fn()
        .mockResolvedValue({ id: ROOM_ID, capacity: 2, archivedAt: null, house: { archivedAt: null } }),
    };
    const subscription = {
      assertRoomUnlocked: jest.fn().mockResolvedValue(undefined),
    };
    const svc = await buildService(prisma, rooms, subscription);
    await expect(svc.create(OWNER_ID, ROOM_ID, CREATE_DTO)).rejects.toThrow(
      /Room is full \(2\/2 slots taken\)/,
    );
    expect(tx.guest.count).toHaveBeenCalled();
    expect(tx.tenancy.create).not.toHaveBeenCalled();
  });

  it('create() on a locked room → throws and never opens a transaction', async () => {
    const prisma = { $transaction: jest.fn() };
    const rooms = {
      assertOwned: jest
        .fn()
        .mockResolvedValue({ id: ROOM_ID, capacity: 2, archivedAt: null, house: { archivedAt: null } }),
    };
    const subscription = {
      assertRoomUnlocked: jest
        .fn()
        .mockRejectedValue(new ForbiddenException('locked')),
    };
    const svc = await buildService(prisma, rooms, subscription);
    await expect(svc.create(OWNER_ID, ROOM_ID, CREATE_DTO)).rejects.toThrow(
      ForbiddenException,
    );
    expect(prisma.$transaction).not.toHaveBeenCalled();
  });

  it('create() under an archived HOUSE → 409 before any lock/capacity check', async () => {
    const prisma = { $transaction: jest.fn() };
    const rooms = {
      assertOwned: jest.fn().mockResolvedValue({
        id: ROOM_ID,
        capacity: 2,
        archivedAt: null,
        house: { archivedAt: new Date() },
      }),
    };
    const subscription = { assertRoomUnlocked: jest.fn() };
    const svc = await buildService(prisma, rooms, subscription);
    await expect(svc.create(OWNER_ID, ROOM_ID, CREATE_DTO)).rejects.toThrow(
      'Cannot add a tenant to an archived house',
    );
    expect(subscription.assertRoomUnlocked).not.toHaveBeenCalled();
    expect(prisma.$transaction).not.toHaveBeenCalled();
  });

  it('regenerateInvite() under an archived HOUSE → 409 and no invite is written', async () => {
    const prisma = {
      tenancy: {
        findFirst: jest.fn().mockResolvedValue({
          id: TENANCY_ID,
          status: TenancyStatus.INVITED,
          room: { house: { archivedAt: new Date() } },
        }),
      },
      $transaction: jest.fn(),
    };
    const svc = await buildService(prisma, {}, {});
    await expect(svc.regenerateInvite(OWNER_ID, TENANCY_ID)).rejects.toThrow(
      'Cannot issue an invite under an archived house',
    );
    expect(prisma.$transaction).not.toHaveBeenCalled();
  });

  it('update() calls assertRoomUnlocked with the tenancy roomId', async () => {
    const { prisma, subscription } = buildUpdateMocks();
    const svc = await buildService(prisma, {}, subscription);
    await svc.update(OWNER_ID, TENANCY_ID, { tenantName: 'New' });
    expect(subscription.assertRoomUnlocked).toHaveBeenCalledWith(ROOM_ID);
  });

  it('me() propagates orderingEnabled and counts guests in occupied', async () => {
    const USER_ID = 'user-uuid';
    const prisma = {
      tenancy: {
        findFirst: jest.fn().mockResolvedValue({
          id: TENANCY_ID,
          userId: USER_ID,
          status: TenancyStatus.ACTIVE,
          room: {
            id: ROOM_ID,
            name: 'Room 1',
            house: {
              name: 'Casa',
              address: '123 St',
              ownerId: OWNER_ID,
              orderingEnabled: true,
            },
            items: [],
            // Two occupying tenancies, one with an active guest → 3 occupants
            // (guests take a slot — same definition as create-tenancy).
            tenancies: [{ _count: { guests: 1 } }, { _count: { guests: 0 } }],
          },
        }),
      },
    };
    const svc = await buildService(prisma, {}, { assertRoomUnlocked: jest.fn() });
    const result = await svc.me(USER_ID);
    expect(result.room.orderingEnabled).toBe(true);
    expect(result.room.occupied).toBe(3);
    // ownerId must NOT be leaked in the room shape
    expect((result.room as Record<string, unknown>).ownerId).toBeUndefined();
  });

  it('archive() is EXEMPT — does NOT call assertRoomUnlocked', async () => {
    const tx = {
      inviteCode: { deleteMany: jest.fn().mockResolvedValue({ count: 0 }) },
      tenancy: { update: jest.fn().mockResolvedValue({ id: TENANCY_ID }) },
      auditLog: { create: jest.fn().mockResolvedValue({}) },
    };
    const prisma = {
      tenancy: {
        findFirst: jest.fn().mockResolvedValue({
          id: TENANCY_ID,
          roomId: ROOM_ID,
          status: TenancyStatus.ACTIVE,
        }),
      },
      bill: { findMany: jest.fn().mockResolvedValue([]) },
      $transaction: jest.fn((cb: (t: typeof tx) => unknown) => cb(tx)),
    };
    const subscription = { assertRoomUnlocked: jest.fn() };
    const svc = await buildService(prisma, {}, subscription);
    await svc.archive(OWNER_ID, TENANCY_ID, {});
    expect(subscription.assertRoomUnlocked).not.toHaveBeenCalled();
    expect(tx.tenancy.update).toHaveBeenCalled();
  });

  it('archive() an already-archived tenancy -> ConflictException, nothing written', async () => {
    const tx = {
      tenancy: { update: jest.fn() },
      auditLog: { create: jest.fn() },
    };
    const prisma = {
      tenancy: {
        findFirst: jest.fn().mockResolvedValue({
          id: TENANCY_ID,
          roomId: ROOM_ID,
          status: TenancyStatus.ARCHIVED,
        }),
      },
      $transaction: jest.fn((cb: (t: typeof tx) => unknown) => cb(tx)),
    };
    const svc = await buildService(prisma, {}, {});
    await expect(svc.archive(OWNER_ID, TENANCY_ID, {})).rejects.toThrow(
      ConflictException,
    );
    expect(tx.tenancy.update).not.toHaveBeenCalled();
  });

  it('me() with no active tenancy -> NotFoundException', async () => {
    const USER_ID = 'user-uuid';
    const prisma = { tenancy: { findFirst: jest.fn().mockResolvedValue(null) } };
    const svc = await buildService(prisma, {}, {});
    await expect(svc.me(USER_ID)).rejects.toThrow(NotFoundException);
  });
});

describe('TenanciesService.create() capacity race (SERIALIZABLE + retry)', () => {
  function buildRaceMocks() {
    const tx = {
      tenancy: {
        count: jest.fn().mockResolvedValue(0),
        create: jest.fn().mockResolvedValue({ id: TENANCY_ID }),
      },
      guest: { count: jest.fn().mockResolvedValue(0) },
      inviteCode: { create: jest.fn().mockResolvedValue({ id: 'inv' }) },
    };
    const rooms = {
      assertOwned: jest
        .fn()
        .mockResolvedValue({ id: ROOM_ID, capacity: 2, archivedAt: null, house: { archivedAt: null } }),
    };
    const subscription = {
      assertRoomUnlocked: jest.fn().mockResolvedValue(undefined),
    };
    return { tx, rooms, subscription };
  }

  it('runs the count+create in a SERIALIZABLE transaction', async () => {
    const { tx, rooms, subscription } = buildRaceMocks();
    const $transaction = jest.fn((cb: (t: typeof tx) => unknown) => cb(tx));
    const svc = await buildService({ $transaction }, rooms, subscription);

    await svc.create(OWNER_ID, ROOM_ID, CREATE_DTO);

    expect($transaction).toHaveBeenCalledWith(expect.any(Function), {
      isolationLevel: Prisma.TransactionIsolationLevel.Serializable,
    });
  });

  it('retries ONCE on a serialization failure (P2034) and succeeds', async () => {
    const { tx, rooms, subscription } = buildRaceMocks();
    const $transaction = jest
      .fn()
      .mockRejectedValueOnce(makeP2034())
      .mockImplementation((cb: (t: typeof tx) => unknown) => cb(tx));
    const svc = await buildService({ $transaction }, rooms, subscription);

    const result = await svc.create(OWNER_ID, ROOM_ID, CREATE_DTO);

    expect($transaction).toHaveBeenCalledTimes(2);
    expect(result).toMatchObject({ id: TENANCY_ID });
  });

  it('409s (not 500s) when the retry also hits P2034', async () => {
    const { rooms, subscription } = buildRaceMocks();
    const $transaction = jest.fn().mockRejectedValue(makeP2034());
    const svc = await buildService({ $transaction }, rooms, subscription);

    await expect(svc.create(OWNER_ID, ROOM_ID, CREATE_DTO)).rejects.toThrow(
      ConflictException,
    );
    expect($transaction).toHaveBeenCalledTimes(2); // initial + one retry only
  });

  it('non-P2034 errors propagate untouched without a retry', async () => {
    const { rooms, subscription } = buildRaceMocks();
    const dbError = new Error('connection reset');
    const $transaction = jest.fn().mockRejectedValue(dbError);
    const svc = await buildService({ $transaction }, rooms, subscription);

    await expect(svc.create(OWNER_ID, ROOM_ID, CREATE_DTO)).rejects.toThrow(
      dbError,
    );
    expect($transaction).toHaveBeenCalledTimes(1);
  });
});

describe('TenanciesService.archive() ghost-bill cleanup', () => {
  function buildArchiveMocks(ghostBills: { id: string }[]) {
    const tx = {
      inviteCode: { deleteMany: jest.fn().mockResolvedValue({ count: 0 }) },
      tenancy: {
        update: jest
          .fn()
          .mockResolvedValue({ id: TENANCY_ID, status: 'ARCHIVED' }),
      },
      auditLog: { create: jest.fn().mockResolvedValue({}) },
    };
    const prisma = {
      tenancy: {
        findFirst: jest.fn().mockResolvedValue({
          id: TENANCY_ID,
          roomId: ROOM_ID,
          status: TenancyStatus.ACTIVE,
        }),
      },
      bill: { findMany: jest.fn().mockResolvedValue(ghostBills) },
      $transaction: jest.fn((cb: (t: typeof tx) => unknown) => cb(tx)),
    };
    const bills = { voidBill: jest.fn().mockResolvedValue({}) };
    return { prisma, tx, bills };
  }

  it('voids unpaid future-dated RENT/GUEST bills via voidBill with reason "Tenancy archived"', async () => {
    const { prisma, bills } = buildArchiveMocks([{ id: 'b1' }, { id: 'b2' }]);
    const svc = await buildService(prisma, {}, {}, bills);

    await svc.archive(OWNER_ID, TENANCY_ID, { moveOut: '2026-07-06' });

    // The ghost query: future-dated (after moveOut) live RENT/GUEST bills
    // without any accepted payment. Bills with accepted money are left alone;
    // past-due debt stays visible.
    const where = (
      prisma.bill.findMany.mock.calls[0][0] as {
        where: Record<string, unknown>;
      }
    ).where;
    expect(where).toEqual({
      tenancyId: TENANCY_ID,
      voidedAt: null,
      type: { in: [BillType.RENT, BillType.GUEST] },
      dueDate: { gt: new Date('2026-07-06') },
      payments: { none: { status: 'ACCEPTED' } },
    });
    expect(bills.voidBill).toHaveBeenCalledTimes(2);
    expect(bills.voidBill).toHaveBeenCalledWith(OWNER_ID, 'b1', {
      reason: 'Tenancy archived',
    });
  });

  it('tolerates a bill voided concurrently (409 from voidBill) and continues', async () => {
    const { prisma, bills } = buildArchiveMocks([{ id: 'b1' }, { id: 'b2' }]);
    bills.voidBill
      .mockRejectedValueOnce(new ConflictException('already voided'))
      .mockResolvedValueOnce({});
    const svc = await buildService(prisma, {}, {}, bills);

    await expect(
      svc.archive(OWNER_ID, TENANCY_ID, {}),
    ).resolves.toMatchObject({ id: TENANCY_ID });
    expect(bills.voidBill).toHaveBeenCalledTimes(2); // b2 still processed
  });

  it('no ghost bills → archive succeeds without voiding anything', async () => {
    const { prisma, bills } = buildArchiveMocks([]);
    const svc = await buildService(prisma, {}, {}, bills);

    await svc.archive(OWNER_ID, TENANCY_ID, {});

    expect(bills.voidBill).not.toHaveBeenCalled();
  });

  it('writes an ARCHIVE_TENANCY audit row inside the archive transaction', async () => {
    const { prisma, tx, bills } = buildArchiveMocks([]);
    const svc = await buildService(prisma, {}, {}, bills);

    await svc.archive(OWNER_ID, TENANCY_ID, {
      moveOut: '2026-07-06',
      moveOutNote: 'Deposit returned',
    });

    expect(tx.auditLog.create).toHaveBeenCalledWith({
      data: {
        actorId: OWNER_ID,
        action: 'ARCHIVE_TENANCY',
        targetType: 'Tenancy',
        targetId: TENANCY_ID,
        metadata: {
          moveOut: new Date('2026-07-06').toISOString(),
          moveOutNote: 'Deposit returned',
        },
      },
    });
  });
});

describe('TenanciesService.archive() deposit/advance settlement', () => {
  const D = (n: number | string) => new Prisma.Decimal(n);

  interface SettlementBill {
    id: string;
    description: string;
    amount: Prisma.Decimal;
    payments: { amount: Prisma.Decimal; status: string }[];
  }

  function buildSettlementMocks(opts: {
    depositHeld: number;
    advanceHeld: number;
    bills: SettlementBill[];
    ghostBills?: { id: string }[];
  }) {
    const tx = {
      inviteCode: { deleteMany: jest.fn().mockResolvedValue({ count: 0 }) },
      tenancy: {
        update: jest
          .fn()
          .mockResolvedValue({ id: TENANCY_ID, status: 'ARCHIVED' }),
      },
      auditLog: { create: jest.fn().mockResolvedValue({}) },
      bill: { findMany: jest.fn().mockResolvedValue(opts.bills) },
      paymentSubmission: { create: jest.fn().mockResolvedValue({}) },
    };
    const prisma = {
      tenancy: {
        findFirst: jest.fn().mockResolvedValue({
          id: TENANCY_ID,
          roomId: ROOM_ID,
          status: TenancyStatus.ACTIVE,
          depositHeld: D(opts.depositHeld),
          advanceHeld: D(opts.advanceHeld),
        }),
      },
      // Ghost-void query runs OUTSIDE the transaction on the plain client.
      bill: { findMany: jest.fn().mockResolvedValue(opts.ghostBills ?? []) },
      $transaction: jest.fn((cb: (t: typeof tx) => unknown) => cb(tx)),
    };
    const bills = { voidBill: jest.fn().mockResolvedValue({}) };
    return { prisma, tx, bills };
  }

  const bill = (
    id: string,
    amount: number,
    accepted = 0,
  ): SettlementBill => ({
    id,
    description: `Bill ${id}`,
    amount: D(amount),
    payments: accepted > 0 ? [{ amount: D(accepted), status: 'ACCEPTED' }] : [],
  });

  it('applies the deposit oldest-first as ACCEPTED sentinel payments, capped per bill', async () => {
    // b1 outstanding 2000 (3000 - 1000 accepted), b2 outstanding 4500.
    const { prisma, tx, bills } = buildSettlementMocks({
      depositHeld: 5000,
      advanceHeld: 0,
      bills: [bill('b1', 3000, 1000), bill('b2', 4500)],
    });
    const svc = await buildService(prisma, {}, {}, bills);

    const result = (await svc.archive(OWNER_ID, TENANCY_ID, {
      applyDeposit: true,
    })) as { settlement: SettlementSummary };

    const creates = tx.paymentSubmission.create.mock.calls.map(
      (c) => (c[0] as { data: Record<string, unknown> }).data,
    );
    expect(creates).toHaveLength(2);
    expect(creates[0]).toMatchObject({
      billId: 'b1',
      proofPath: 'deposit-settlement',
      status: 'ACCEPTED',
      decidedAt: expect.any(Date),
    });
    expect(String(creates[0].amount)).toBe('2000'); // never over-applied
    expect(creates[1]).toMatchObject({ billId: 'b2' });
    expect(String(creates[1].amount)).toBe('3000'); // pool exhausted, partial
    expect(result.settlement).toMatchObject({
      appliedTotal: '5000.00',
      refundDue: '0.00',
      depositApplied: '5000.00',
      advanceApplied: '0.00',
    });
    // The consumed deposit leaves the held state.
    const updateData = (
      tx.tenancy.update.mock.calls[0][0] as { data: Record<string, unknown> }
    ).data;
    expect(String(updateData.depositHeld)).toBe('0');
    expect(updateData.advanceHeld).toBeUndefined(); // not applied → untouched
  });

  it('records the unapplied remainder as refund-due in the audit payload', async () => {
    // Pool 7000 (5000 deposit + 2000 advance) vs 4000 outstanding.
    const { prisma, tx, bills } = buildSettlementMocks({
      depositHeld: 5000,
      advanceHeld: 2000,
      bills: [bill('b1', 4000)],
    });
    const svc = await buildService(prisma, {}, {}, bills);

    await svc.archive(OWNER_ID, TENANCY_ID, {
      moveOut: '2026-07-06',
      applyDeposit: true,
      applyAdvance: true,
    });

    const metadata = (
      tx.auditLog.create.mock.calls[0][0] as {
        data: { metadata: Record<string, unknown> };
      }
    ).data.metadata;
    expect(metadata.settlement).toEqual({
      depositApplied: '4000.00',
      advanceApplied: '0.00', // deposit consumed first — reporting split
      appliedTotal: '4000.00',
      refundDue: '3000.00',
      applications: [
        { billId: 'b1', description: 'Bill b1', amount: '4000.00' },
      ],
    });
    // Both held amounts are released even when only partially applied.
    const updateData = (
      tx.tenancy.update.mock.calls[0][0] as { data: Record<string, unknown> }
    ).data;
    expect(String(updateData.depositHeld)).toBe('0');
    expect(String(updateData.advanceHeld)).toBe('0');
  });

  it('skips fully-paid bills without writing a payment', async () => {
    const { prisma, tx, bills } = buildSettlementMocks({
      depositHeld: 1000,
      advanceHeld: 0,
      bills: [bill('paid', 3000, 3000), bill('due', 2000)],
    });
    const svc = await buildService(prisma, {}, {}, bills);

    await svc.archive(OWNER_ID, TENANCY_ID, { applyDeposit: true });

    const creates = tx.paymentSubmission.create.mock.calls.map(
      (c) => (c[0] as { data: { billId: string } }).data,
    );
    expect(creates).toHaveLength(1);
    expect(creates[0].billId).toBe('due');
  });

  it('409s when nothing is held, before opening a transaction', async () => {
    const { prisma, bills } = buildSettlementMocks({
      depositHeld: 0,
      advanceHeld: 0,
      bills: [bill('b1', 4000)],
    });
    const svc = await buildService(prisma, {}, {}, bills);

    await expect(
      svc.archive(OWNER_ID, TENANCY_ID, { applyDeposit: true }),
    ).rejects.toThrow(
      'Nothing to apply: this tenancy holds no deposit or advance',
    );
    expect(prisma.$transaction).not.toHaveBeenCalled();
  });

  it('409s when only the flag for an empty pot is set (deposit 0, advance held)', async () => {
    const { prisma, bills } = buildSettlementMocks({
      depositHeld: 0,
      advanceHeld: 2000,
      bills: [bill('b1', 4000)],
    });
    const svc = await buildService(prisma, {}, {}, bills);

    await expect(
      svc.archive(OWNER_ID, TENANCY_ID, { applyDeposit: true }),
    ).rejects.toThrow(ConflictException);
  });

  it('excludes soon-to-be-voided ghost bills from settlement and still voids them after', async () => {
    const { prisma, tx, bills } = buildSettlementMocks({
      depositHeld: 5000,
      advanceHeld: 0,
      bills: [bill('b1', 4000)],
      ghostBills: [{ id: 'ghost-1' }],
    });
    const svc = await buildService(prisma, {}, {}, bills);

    await svc.archive(OWNER_ID, TENANCY_ID, {
      moveOut: '2026-07-06',
      applyDeposit: true,
    });

    // Settlement query (inside the tx) skips exactly the ghost-void shape.
    const where = (
      tx.bill.findMany.mock.calls[0][0] as { where: Record<string, unknown> }
    ).where;
    expect(where).toEqual({
      tenancyId: TENANCY_ID,
      voidedAt: null,
      NOT: {
        type: { in: [BillType.RENT, BillType.GUEST] },
        dueDate: { gt: new Date('2026-07-06') },
        payments: { none: { status: 'ACCEPTED' } },
      },
    });
    // Ghost cleanup still runs afterwards, untouched by the settlement.
    expect(bills.voidBill).toHaveBeenCalledWith(OWNER_ID, 'ghost-1', {
      reason: 'Tenancy archived',
    });
  });

  it('plain archive (no flags) writes no settlement payment and no settlement metadata', async () => {
    const { prisma, tx, bills } = buildSettlementMocks({
      depositHeld: 5000,
      advanceHeld: 0,
      bills: [bill('b1', 4000)],
    });
    const svc = await buildService(prisma, {}, {}, bills);

    await svc.archive(OWNER_ID, TENANCY_ID, { moveOutNote: 'Settled offline' });

    expect(tx.paymentSubmission.create).not.toHaveBeenCalled();
    expect(tx.bill.findMany).not.toHaveBeenCalled();
    const metadata = (
      tx.auditLog.create.mock.calls[0][0] as {
        data: { metadata: Record<string, unknown> };
      }
    ).data.metadata;
    expect(metadata.settlement).toBeUndefined();
    const updateData = (
      tx.tenancy.update.mock.calls[0][0] as { data: Record<string, unknown> }
    ).data;
    expect(updateData.depositHeld).toBeUndefined();
    expect(updateData.advanceHeld).toBeUndefined();
  });
});

describe('TenanciesService.update() rent-change audit', () => {
  it('audits UPDATE_RENT with from/to when monthlyRent actually changes', async () => {
    const { prisma, tx, subscription } = buildUpdateMocks(); // stored: 4500
    const svc = await buildService(prisma, {}, subscription);

    await svc.update(OWNER_ID, TENANCY_ID, { monthlyRent: 5000 });

    expect(tx.tenancy.update).toHaveBeenCalled();
    expect(tx.auditLog.create).toHaveBeenCalledWith({
      data: {
        actorId: OWNER_ID,
        action: 'UPDATE_RENT',
        targetType: 'Tenancy',
        targetId: TENANCY_ID,
        metadata: { from: '4500', to: '5000' },
      },
    });
  });

  it('same amount re-sent → NO audit row (no-op edits stay silent)', async () => {
    const { prisma, tx, subscription } = buildUpdateMocks();
    const svc = await buildService(prisma, {}, subscription);

    await svc.update(OWNER_ID, TENANCY_ID, { monthlyRent: 4500 });

    expect(tx.tenancy.update).toHaveBeenCalled();
    expect(tx.auditLog.create).not.toHaveBeenCalled();
  });

  it('non-rent edits (name/dueDay) → NO audit row', async () => {
    const { prisma, tx, subscription } = buildUpdateMocks();
    const svc = await buildService(prisma, {}, subscription);

    await svc.update(OWNER_ID, TENANCY_ID, { tenantName: 'New', dueDay: 10 });

    expect(tx.auditLog.create).not.toHaveBeenCalled();
  });
});

describe('TenanciesService.list() tenant-name search', () => {
  async function runList(query: {
    status?: TenancyStatus;
    q?: string;
  }): Promise<Record<string, unknown>> {
    const findMany = jest.fn().mockResolvedValue([]);
    const svc = await buildService(
      { tenancy: { findMany } },
      {},
      { assertRoomUnlocked: jest.fn() },
    );
    await svc.list(OWNER_ID, query);
    return (findMany.mock.calls[0][0] as { where: Record<string, unknown> })
      .where;
  }

  it('adds a case-insensitive contains filter for q, additive to status', async () => {
    const where = await runList({ status: TenancyStatus.ACTIVE, q: 'juan' });
    expect(where).toEqual({
      room: { house: { ownerId: OWNER_ID } },
      status: TenancyStatus.ACTIVE,
      tenantName: { contains: 'juan', mode: 'insensitive' },
    });
  });

  it('no q → the where is unchanged (backward compatible)', async () => {
    const where = await runList({});
    expect(where).toEqual({ room: { house: { ownerId: OWNER_ID } } });
  });
});

describe('TenanciesService.list() cursor pagination', () => {
  const row = (id: string) => ({ id });
  const firstArg = (findMany: jest.Mock): Prisma.TenancyFindManyArgs => {
    const calls = findMany.mock.calls as Prisma.TenancyFindManyArgs[][];
    return calls[0][0];
  };
  async function buildList(rows: { id: string }[]) {
    const findMany = jest.fn().mockResolvedValue(rows);
    const svc = await buildService(
      { tenancy: { findMany } },
      {},
      { assertRoomUnlocked: jest.fn() },
    );
    return { svc, findMany };
  }

  it('defaults to a page size of 20, over-fetching one row to detect more', async () => {
    const { svc, findMany } = await buildList([row('a'), row('b')]);

    const result = await svc.list(OWNER_ID, {});

    const arg = firstArg(findMany);
    expect(arg.take).toBe(21); // limit (20) + 1 sentinel
    expect(arg.orderBy).toEqual([{ createdAt: 'desc' }, { id: 'desc' }]);
    expect(arg.skip).toBeUndefined();
    expect(arg.cursor).toBeUndefined();
    // Two rows, fewer than the page size → no further page.
    expect(result.items).toHaveLength(2);
    expect(result.nextCursor).toBeNull();
  });

  it('honors a custom limit and returns nextCursor when more rows exist', async () => {
    // limit 2 → take 3; three rows back means a third page item exists.
    const { svc, findMany } = await buildList([row('a'), row('b'), row('c')]);

    const result = await svc.list(OWNER_ID, { limit: 2 });

    expect(firstArg(findMany).take).toBe(3);
    expect(result.items.map((t) => t.id)).toEqual(['a', 'b']);
    expect(result.nextCursor).toBe('b'); // last returned id, not the sentinel
  });

  it('clamps an over-max limit to 100', async () => {
    const { svc, findMany } = await buildList([]);

    await svc.list(OWNER_ID, { limit: 9999 });

    expect(firstArg(findMany).take).toBe(101); // 100 + 1
  });

  it('advances past a cursor (cursor + skip:1) with q still in the where', async () => {
    const { svc, findMany } = await buildList([row('c'), row('d')]);

    await svc.list(OWNER_ID, { limit: 2, cursor: 'b', q: 'juan' });

    const arg = firstArg(findMany);
    expect(arg.cursor).toEqual({ id: 'b' });
    expect(arg.skip).toBe(1); // skip the cursor row itself
    expect(arg.where).toEqual({
      room: { house: { ownerId: OWNER_ID } },
      tenantName: { contains: 'juan', mode: 'insensitive' },
    });
  });
});

describe('TenanciesService invite lifecycle', () => {
  const NOW = Date.now();
  const HOUR = 60 * 60 * 1000;
  const invite = (over: Partial<{ usedAt: Date | null; expiresAt: Date }>) => ({
    id: 'inv-1',
    code: 'ABCD2345',
    usedAt: null,
    expiresAt: new Date(NOW + HOUR),
    createdAt: new Date(NOW - HOUR),
    tenancy: { id: TENANCY_ID, tenantName: 'Juan' },
    ...over,
  });

  describe('listInvites()', () => {
    async function run(
      rows: unknown[],
      query: Parameters<TenanciesService['listInvites']>[1] = {},
    ) {
      const findMany = jest.fn().mockResolvedValue(rows);
      const svc = await buildService(
        { inviteCode: { findMany } },
        {},
        { assertRoomUnlocked: jest.fn() },
      );
      const result = await svc.listInvites(OWNER_ID, query);
      return { result, findMany };
    }

    it('derives status: used beats expired; unexpired+unused is active', async () => {
      const { result } = await run([
        invite({ usedAt: new Date(NOW - HOUR), expiresAt: new Date(NOW - 1) }),
        invite({ expiresAt: new Date(NOW - 1) }),
        invite({}),
      ]);
      expect(result.map((r) => r.status)).toEqual([
        'used',
        'expired',
        'active',
      ]);
    });

    it('scopes to the owner and maps the status filter to where clauses', async () => {
      const { findMany } = await run([], { status: 'active' });
      const where = (
        findMany.mock.calls[0][0] as { where: Record<string, unknown> }
      ).where;
      expect(where.tenancy).toEqual({
        room: { house: { ownerId: OWNER_ID } },
      });
      expect(where.usedAt).toBeNull();
      expect(where.expiresAt).toEqual({ gt: expect.any(Date) });
    });

    it('houseId narrows the room scope inside the SAME owner-scoped where', async () => {
      const { findMany } = await run([], { houseId: 'house-uuid' });
      const where = (
        findMany.mock.calls[0][0] as { where: Record<string, unknown> }
      ).where;
      expect(where.tenancy).toEqual({
        room: { houseId: 'house-uuid', house: { ownerId: OWNER_ID } },
      });
    });
  });

  describe('revokeInvite()', () => {
    function revokePrisma(opts: {
      found: unknown;
      deletedCount?: number;
    }) {
      return {
        inviteCode: {
          findFirst: jest.fn().mockResolvedValue(opts.found),
          deleteMany: jest
            .fn()
            .mockResolvedValue({ count: opts.deletedCount ?? 1 }),
        },
      };
    }

    it('deletes an unused, owned code (conditional on usedAt: null)', async () => {
      const prisma = revokePrisma({ found: { id: 'inv-1', usedAt: null } });
      const svc = await buildService(prisma, {}, {});

      await expect(svc.revokeInvite(OWNER_ID, 'inv-1')).resolves.toEqual({
        revoked: true,
      });
      expect(prisma.inviteCode.deleteMany).toHaveBeenCalledWith({
        where: { id: 'inv-1', usedAt: null },
      });
      // Ownership pushed into the lookup where (IDOR-safe pattern).
      const lookupWhere = (
        prisma.inviteCode.findFirst.mock.calls[0][0] as {
          where: Record<string, unknown>;
        }
      ).where;
      expect(lookupWhere).toEqual({
        id: 'inv-1',
        tenancy: { room: { house: { ownerId: OWNER_ID } } },
      });
    });

    it("404s a missing or another owner's code without deleting", async () => {
      const prisma = revokePrisma({ found: null });
      const svc = await buildService(prisma, {}, {});

      await expect(svc.revokeInvite(OWNER_ID, 'inv-x')).rejects.toThrow(
        NotFoundException,
      );
      expect(prisma.inviteCode.deleteMany).not.toHaveBeenCalled();
    });

    it('409s a used code (history must stay)', async () => {
      const prisma = revokePrisma({
        found: { id: 'inv-1', usedAt: new Date() },
      });
      const svc = await buildService(prisma, {}, {});

      await expect(svc.revokeInvite(OWNER_ID, 'inv-1')).rejects.toThrow(
        ConflictException,
      );
      expect(prisma.inviteCode.deleteMany).not.toHaveBeenCalled();
    });

    it('race: code used between check and delete (count 0) → 409', async () => {
      const prisma = revokePrisma({
        found: { id: 'inv-1', usedAt: null },
        deletedCount: 0,
      });
      const svc = await buildService(prisma, {}, {});

      await expect(svc.revokeInvite(OWNER_ID, 'inv-1')).rejects.toThrow(
        ConflictException,
      );
    });
  });
});

describe('TenanciesService invite TTL (INVITE_CODE_TTL_HOURS)', () => {
  const NOW = new Date('2026-07-10T12:00:00Z').getTime();
  const HOUR_MS = 60 * 60 * 1000;
  const DEFAULT_TTL_MS = 7 * 24 * HOUR_MS; // historical hardcoded 7 days

  beforeEach(() => {
    jest.spyOn(Date, 'now').mockReturnValue(NOW);
  });
  afterEach(() => {
    jest.restoreAllMocks();
  });

  /** Regenerates an invite and returns the expiresAt the service computed. */
  async function expiryWithEnv(env: Record<string, unknown>): Promise<Date> {
    const tx = {
      inviteCode: {
        deleteMany: jest.fn().mockResolvedValue({ count: 1 }),
        create: jest.fn().mockResolvedValue({ id: 'inv' }),
      },
    };
    const prisma = {
      tenancy: {
        findFirst: jest.fn().mockResolvedValue({
          id: TENANCY_ID,
          status: TenancyStatus.INVITED,
          room: { house: { archivedAt: null } },
        }),
      },
      $transaction: jest.fn((cb: (t: typeof tx) => unknown) => cb(tx)),
    };
    const svc = await buildService(
      prisma,
      {},
      {},
      { voidBill: jest.fn() },
      env,
    );
    await svc.regenerateInvite(OWNER_ID, TENANCY_ID);
    const data = (
      tx.inviteCode.create.mock.calls[0][0] as { data: { expiresAt: Date } }
    ).data;
    return data.expiresAt;
  }

  it('unset → keeps the historical 7-day default', async () => {
    const expiresAt = await expiryWithEnv({});
    expect(expiresAt.getTime()).toBe(NOW + DEFAULT_TTL_MS);
  });

  it('set to a positive integer → that many hours', async () => {
    const expiresAt = await expiryWithEnv({ INVITE_CODE_TTL_HOURS: '48' });
    expect(expiresAt.getTime()).toBe(NOW + 48 * HOUR_MS);
  });

  it.each([['abc'], ['-5'], ['0'], ['1.5'], ['']])(
    'invalid value %p → falls back to the default (never a broken expiry)',
    async (raw) => {
      const expiresAt = await expiryWithEnv({ INVITE_CODE_TTL_HOURS: raw });
      expect(expiresAt.getTime()).toBe(NOW + DEFAULT_TTL_MS);
    },
  );
});

describe('TenanciesService.detail() gov-ID/address scoping', () => {
  const USER = {
    id: 'user-uuid',
    email: 'juan@example.com',
    name: 'Juan',
    phone: '0917',
    avatarPath: 'avatars/juan.jpg',
    permanentAddress: '123 Mabini St',
    idType: 'Drivers License',
    idNumber: 'N01-23-456789',
  };

  async function runDetail(status: TenancyStatus, user: object | null = USER) {
    const prisma = {
      tenancy: {
        findFirst: jest.fn().mockResolvedValue({
          id: TENANCY_ID,
          status,
          tenantName: 'Juan',
          room: { id: ROOM_ID, name: 'Room 1', house: { id: 'h', name: 'C' } },
          user,
          invites: [],
        }),
      },
    };
    const svc = await buildService(prisma, {}, {});
    return svc.detail(OWNER_ID, TENANCY_ID);
  }

  it('ACTIVE tenancy → owner sees permanentAddress and idNumber', async () => {
    const result = await runDetail(TenancyStatus.ACTIVE);
    expect(result.user).toMatchObject({
      permanentAddress: '123 Mabini St',
      idNumber: 'N01-23-456789',
    });
  });

  it('ARCHIVED tenancy → permanentAddress/idNumber are nulled, name/contact kept for the ledger', async () => {
    const result = await runDetail(TenancyStatus.ARCHIVED);
    expect(result.user).toMatchObject({
      permanentAddress: null,
      idNumber: null,
      // Ledger labeling survives the scoping.
      name: 'Juan',
      email: 'juan@example.com',
      phone: '0917',
    });
  });

  it('unregistered (user: null) tenancy → user stays null, no crash', async () => {
    const result = await runDetail(TenancyStatus.INVITED, null);
    expect(result.user).toBeNull();
  });
});
