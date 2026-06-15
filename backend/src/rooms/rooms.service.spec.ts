import { ForbiddenException } from '@nestjs/common';
import { Test, TestingModule } from '@nestjs/testing';
import { HousesService } from '../houses/houses.service';
import { PrismaService } from '../prisma/prisma.service';
import { SubscriptionService } from '../subscription/subscription.service';
import { RoomsService } from './rooms.service';

const OWNER_ID = 'owner-uuid';
const ROOM_ID = 'room-uuid';
const HOUSE_ID = 'house-uuid';

function buildRoom(lockedAt: Date | null, archivedAt: Date | null = null) {
  return {
    id: ROOM_ID,
    houseId: HOUSE_ID,
    name: 'R',
    capacity: 2,
    lockedAt,
    archivedAt,
  };
}

async function buildService(
  prismaMock: object,
  subscriptionMock: object,
): Promise<RoomsService> {
  const module: TestingModule = await Test.createTestingModule({
    providers: [
      RoomsService,
      { provide: PrismaService, useValue: prismaMock },
      // HousesService is only used via assertOwned in create(); these tests
      // exercise room-id paths that use RoomsService.assertOwned directly.
      { provide: HousesService, useValue: { assertOwned: jest.fn() } },
      { provide: SubscriptionService, useValue: subscriptionMock },
    ],
  }).compile();
  return module.get<RoomsService>(RoomsService);
}

describe('RoomsService.lock()', () => {
  it('unlocked room → sets lockedAt and returns updated', async () => {
    const updated = buildRoom(new Date());
    const prisma = {
      room: {
        findFirst: jest.fn().mockResolvedValue(buildRoom(null)),
        update: jest.fn().mockResolvedValue(updated),
      },
    };
    const svc = await buildService(prisma, {});
    const result = await svc.lock(OWNER_ID, ROOM_ID);
    expect(prisma.room.update).toHaveBeenCalledWith({
      where: { id: ROOM_ID },
      data: { lockedAt: expect.any(Date) as Date },
    });
    expect(result).toBe(updated);
  });

  it('already-locked room → idempotent no-op (no update)', async () => {
    const locked = buildRoom(new Date());
    const prisma = {
      room: {
        findFirst: jest.fn().mockResolvedValue(locked),
        update: jest.fn(),
      },
    };
    const svc = await buildService(prisma, {});
    const result = await svc.lock(OWNER_ID, ROOM_ID);
    expect(prisma.room.update).not.toHaveBeenCalled();
    expect(result).toBe(locked);
  });
});

describe('RoomsService.unlock()', () => {
  it('locked room, house unlocked, within cap → clears lockedAt', async () => {
    const updated = buildRoom(null);
    const prisma = {
      room: {
        findFirst: jest.fn().mockResolvedValue(buildRoom(new Date())),
        update: jest.fn().mockResolvedValue(updated),
      },
      boardingHouse: {
        findUnique: jest.fn().mockResolvedValue({ lockedAt: null }),
      },
    };
    const subscription = {
      assertCanAddRoom: jest.fn().mockResolvedValue(undefined),
    };
    const svc = await buildService(prisma, subscription);
    const result = await svc.unlock(OWNER_ID, ROOM_ID);
    expect(subscription.assertCanAddRoom).toHaveBeenCalledWith(
      OWNER_ID,
      HOUSE_ID,
    );
    expect(prisma.room.update).toHaveBeenCalledWith({
      where: { id: ROOM_ID },
      data: { lockedAt: null },
    });
    expect(result).toBe(updated);
  });

  it('locked room but parent house locked → throws "Unlock the boarding house first."', async () => {
    const prisma = {
      room: {
        findFirst: jest.fn().mockResolvedValue(buildRoom(new Date())),
        update: jest.fn(),
      },
      boardingHouse: {
        findUnique: jest.fn().mockResolvedValue({ lockedAt: new Date() }),
      },
    };
    const subscription = { assertCanAddRoom: jest.fn() };
    const svc = await buildService(prisma, subscription);
    await expect(svc.unlock(OWNER_ID, ROOM_ID)).rejects.toThrow(
      'Unlock the boarding house first.',
    );
    expect(subscription.assertCanAddRoom).not.toHaveBeenCalled();
    expect(prisma.room.update).not.toHaveBeenCalled();
  });

  it('locked room over cap → throws and does not clear lockedAt', async () => {
    const prisma = {
      room: {
        findFirst: jest.fn().mockResolvedValue(buildRoom(new Date())),
        update: jest.fn(),
      },
      boardingHouse: {
        findUnique: jest.fn().mockResolvedValue({ lockedAt: null }),
      },
    };
    const subscription = {
      assertCanAddRoom: jest
        .fn()
        .mockRejectedValue(new ForbiddenException('over cap')),
    };
    const svc = await buildService(prisma, subscription);
    await expect(svc.unlock(OWNER_ID, ROOM_ID)).rejects.toThrow(
      ForbiddenException,
    );
    expect(prisma.room.update).not.toHaveBeenCalled();
  });

  it('already-unlocked room → idempotent no-op (no cap check, no update)', async () => {
    const unlocked = buildRoom(null);
    const prisma = {
      room: {
        findFirst: jest.fn().mockResolvedValue(unlocked),
        update: jest.fn(),
      },
      boardingHouse: { findUnique: jest.fn() },
    };
    const subscription = { assertCanAddRoom: jest.fn() };
    const svc = await buildService(prisma, subscription);
    const result = await svc.unlock(OWNER_ID, ROOM_ID);
    expect(prisma.boardingHouse.findUnique).not.toHaveBeenCalled();
    expect(subscription.assertCanAddRoom).not.toHaveBeenCalled();
    expect(prisma.room.update).not.toHaveBeenCalled();
    expect(result).toBe(unlocked);
  });
});

describe('RoomsService write-guard wiring', () => {
  it('update() calls assertRoomUnlocked before mutating', async () => {
    const prisma = {
      room: {
        findFirst: jest.fn().mockResolvedValue(buildRoom(null)),
        update: jest.fn().mockResolvedValue(buildRoom(null)),
      },
    };
    const subscription = {
      assertRoomUnlocked: jest.fn().mockResolvedValue(undefined),
    };
    const svc = await buildService(prisma, subscription);
    await svc.update(OWNER_ID, ROOM_ID, { name: 'New' });
    expect(subscription.assertRoomUnlocked).toHaveBeenCalledWith(ROOM_ID);
  });

  it('update() on a locked room → throws and never updates', async () => {
    const prisma = {
      room: {
        findFirst: jest.fn().mockResolvedValue(buildRoom(new Date())),
        update: jest.fn(),
      },
    };
    const subscription = {
      assertRoomUnlocked: jest
        .fn()
        .mockRejectedValue(new ForbiddenException('locked')),
    };
    const svc = await buildService(prisma, subscription);
    await expect(
      svc.update(OWNER_ID, ROOM_ID, { name: 'New' }),
    ).rejects.toThrow(ForbiddenException);
    expect(prisma.room.update).not.toHaveBeenCalled();
  });

  it('archive() is EXEMPT — does NOT call assertRoomUnlocked', async () => {
    const prisma = {
      room: {
        findFirst: jest.fn().mockResolvedValue(buildRoom(null)),
        update: jest.fn().mockResolvedValue(buildRoom(null, new Date())),
      },
      tenancy: { count: jest.fn().mockResolvedValue(0) },
    };
    const subscription = { assertRoomUnlocked: jest.fn() };
    const svc = await buildService(prisma, subscription);
    await svc.archive(OWNER_ID, ROOM_ID);
    expect(subscription.assertRoomUnlocked).not.toHaveBeenCalled();
    expect(prisma.room.update).toHaveBeenCalled();
  });
});
