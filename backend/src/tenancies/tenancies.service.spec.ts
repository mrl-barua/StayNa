import { ForbiddenException } from '@nestjs/common';
import { Test, TestingModule } from '@nestjs/testing';
import { TenancyStatus } from '@prisma/client';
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
    ],
  }).compile();
  return module.get<TenanciesService>(TenanciesService);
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

  it('me() propagates orderingEnabled from the house to the room shape', async () => {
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
            _count: { tenancies: 1 },
          },
        }),
      },
    };
    const svc = await buildService(prisma, {}, { assertRoomUnlocked: jest.fn() });
    const result = await svc.me(USER_ID);
    expect(result.room.orderingEnabled).toBe(true);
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
      $transaction: jest.fn((cb: (t: typeof tx) => unknown) => cb(tx)),
    };
    const subscription = { assertRoomUnlocked: jest.fn() };
    const svc = await buildService(prisma, {}, subscription);
    await svc.archive(OWNER_ID, TENANCY_ID, {});
    expect(subscription.assertRoomUnlocked).not.toHaveBeenCalled();
    expect(tx.tenancy.update).toHaveBeenCalled();
  });
});
