import { ConflictException, ForbiddenException } from '@nestjs/common';
import { Test, TestingModule } from '@nestjs/testing';
import { BillType, Prisma, TenancyStatus } from '@prisma/client';
import { BillsService } from '../bills/bills.service';
import { BrandingService } from '../branding/branding.service';
import { PrismaService } from '../prisma/prisma.service';
import { RoomsService } from '../rooms/rooms.service';
import { SubscriptionService } from '../subscription/subscription.service';
import { TenanciesService } from './tenancies.service';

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
        .mockResolvedValue({ id: ROOM_ID, capacity: 2, archivedAt: null }),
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
        .mockResolvedValue({ id: ROOM_ID, capacity: 2, archivedAt: null }),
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
        .mockResolvedValue({ id: ROOM_ID, capacity: 2, archivedAt: null }),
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

  it('update() calls assertRoomUnlocked with the tenancy roomId', async () => {
    const prisma = {
      tenancy: {
        findFirst: jest.fn().mockResolvedValue({
          id: TENANCY_ID,
          roomId: ROOM_ID,
          status: TenancyStatus.ACTIVE,
        }),
        update: jest.fn().mockResolvedValue({ id: TENANCY_ID }),
      },
    };
    const subscription = {
      assertRoomUnlocked: jest.fn().mockResolvedValue(undefined),
    };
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
        .mockResolvedValue({ id: ROOM_ID, capacity: 2, archivedAt: null }),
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
});
