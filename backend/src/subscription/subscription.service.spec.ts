import { BadRequestException, ForbiddenException } from '@nestjs/common';
import { Test, TestingModule } from '@nestjs/testing';
import { Tier, TenancyStatus } from '@prisma/client';
import { PrismaService } from '../prisma/prisma.service';
import { SubscriptionService } from './subscription.service';

const OWNER_ID = 'owner-uuid';
const HOUSE_ID = 'house-uuid';

function buildPrismaMock(tier: Tier, houseCount: number, roomCount: number) {
  return {
    user: {
      findUniqueOrThrow: jest.fn().mockResolvedValue({ tier }),
    },
    boardingHouse: {
      count: jest.fn().mockResolvedValue(houseCount),
    },
    room: {
      count: jest.fn().mockResolvedValue(roomCount),
    },
  };
}

async function buildService(prismaMock: object): Promise<SubscriptionService> {
  const module: TestingModule = await Test.createTestingModule({
    providers: [
      SubscriptionService,
      { provide: PrismaService, useValue: prismaMock },
    ],
  }).compile();
  return module.get<SubscriptionService>(SubscriptionService);
}

// ---------------------------------------------------------------------------
// assertCanAddHouse
// ---------------------------------------------------------------------------
describe('SubscriptionService.assertCanAddHouse()', () => {
  it('FREE owner with 0 active houses → resolves', async () => {
    const prisma = buildPrismaMock(Tier.FREE, 0, 0);
    const svc = await buildService(prisma);
    await expect(svc.assertCanAddHouse(OWNER_ID)).resolves.toBeUndefined();
  });

  it('FREE owner with 1 active house → throws ForbiddenException', async () => {
    const prisma = buildPrismaMock(Tier.FREE, 1, 0);
    const svc = await buildService(prisma);
    await expect(svc.assertCanAddHouse(OWNER_ID)).rejects.toThrow(
      ForbiddenException,
    );
  });

  it('STANDARD owner with 4 active houses → resolves', async () => {
    const prisma = buildPrismaMock(Tier.STANDARD, 4, 0);
    const svc = await buildService(prisma);
    await expect(svc.assertCanAddHouse(OWNER_ID)).resolves.toBeUndefined();
  });

  it('STANDARD owner with 5 active houses → throws ForbiddenException', async () => {
    const prisma = buildPrismaMock(Tier.STANDARD, 5, 0);
    const svc = await buildService(prisma);
    await expect(svc.assertCanAddHouse(OWNER_ID)).rejects.toThrow(
      ForbiddenException,
    );
  });

  it('PRO owner with 99 active houses → resolves (unlimited)', async () => {
    const prisma = buildPrismaMock(Tier.PRO, 99, 0);
    const svc = await buildService(prisma);
    await expect(svc.assertCanAddHouse(OWNER_ID)).resolves.toBeUndefined();
  });

  it('house count query uses { ownerId, lockedAt: null }', async () => {
    const prisma = buildPrismaMock(Tier.FREE, 0, 0);
    const svc = await buildService(prisma);
    await svc.assertCanAddHouse(OWNER_ID);
    expect(prisma.boardingHouse.count).toHaveBeenCalledWith({
      where: { ownerId: OWNER_ID, lockedAt: null },
    });
  });
});

// ---------------------------------------------------------------------------
// assertCanAddRoom
// ---------------------------------------------------------------------------
describe('SubscriptionService.assertCanAddRoom()', () => {
  it('FREE house with 4 active rooms → resolves', async () => {
    const prisma = buildPrismaMock(Tier.FREE, 0, 4);
    const svc = await buildService(prisma);
    await expect(
      svc.assertCanAddRoom(OWNER_ID, HOUSE_ID),
    ).resolves.toBeUndefined();
  });

  it('FREE house with 5 active rooms → throws ForbiddenException', async () => {
    const prisma = buildPrismaMock(Tier.FREE, 0, 5);
    const svc = await buildService(prisma);
    await expect(svc.assertCanAddRoom(OWNER_ID, HOUSE_ID)).rejects.toThrow(
      ForbiddenException,
    );
  });

  it('STANDARD house with 999 active rooms → resolves (unlimited)', async () => {
    const prisma = buildPrismaMock(Tier.STANDARD, 0, 999);
    const svc = await buildService(prisma);
    await expect(
      svc.assertCanAddRoom(OWNER_ID, HOUSE_ID),
    ).resolves.toBeUndefined();
  });

  it('PRO house with 999 active rooms → resolves (unlimited)', async () => {
    const prisma = buildPrismaMock(Tier.PRO, 0, 999);
    const svc = await buildService(prisma);
    await expect(
      svc.assertCanAddRoom(OWNER_ID, HOUSE_ID),
    ).resolves.toBeUndefined();
  });

  it('room count query uses { houseId, archivedAt: null, lockedAt: null }', async () => {
    const prisma = buildPrismaMock(Tier.FREE, 0, 0);
    const svc = await buildService(prisma);
    await svc.assertCanAddRoom(OWNER_ID, HOUSE_ID);
    expect(prisma.room.count).toHaveBeenCalledWith({
      where: { houseId: HOUSE_ID, archivedAt: null, lockedAt: null },
    });
  });
});

// ---------------------------------------------------------------------------
// assertHouseUnlocked
// ---------------------------------------------------------------------------
describe('SubscriptionService.assertHouseUnlocked()', () => {
  const ROOM_ID = 'room-uuid';

  it('unlocked house (lockedAt null) → resolves', async () => {
    const prisma = {
      boardingHouse: {
        findUnique: jest.fn().mockResolvedValue({ lockedAt: null }),
      },
    };
    const svc = await buildService(prisma);
    await expect(svc.assertHouseUnlocked(HOUSE_ID)).resolves.toBeUndefined();
    expect(prisma.boardingHouse.findUnique).toHaveBeenCalledWith({
      where: { id: HOUSE_ID },
      select: { lockedAt: true },
    });
  });

  it('locked house → throws ForbiddenException', async () => {
    const prisma = {
      boardingHouse: {
        findUnique: jest.fn().mockResolvedValue({ lockedAt: new Date() }),
      },
    };
    const svc = await buildService(prisma);
    await expect(svc.assertHouseUnlocked(HOUSE_ID)).rejects.toThrow(
      ForbiddenException,
    );
  });

  // ------------------------------------------------------------------------
  // assertRoomUnlocked
  // ------------------------------------------------------------------------
  it('room + house both unlocked → resolves', async () => {
    const prisma = {
      room: {
        findUnique: jest
          .fn()
          .mockResolvedValue({ lockedAt: null, house: { lockedAt: null } }),
      },
    };
    const svc = await buildService(prisma);
    await expect(svc.assertRoomUnlocked(ROOM_ID)).resolves.toBeUndefined();
    expect(prisma.room.findUnique).toHaveBeenCalledWith({
      where: { id: ROOM_ID },
      select: { lockedAt: true, house: { select: { lockedAt: true } } },
    });
  });

  it('room locked → throws ForbiddenException', async () => {
    const prisma = {
      room: {
        findUnique: jest.fn().mockResolvedValue({
          lockedAt: new Date(),
          house: { lockedAt: null },
        }),
      },
    };
    const svc = await buildService(prisma);
    await expect(svc.assertRoomUnlocked(ROOM_ID)).rejects.toThrow(
      ForbiddenException,
    );
  });

  it('room unlocked but parent house locked → throws ForbiddenException', async () => {
    const prisma = {
      room: {
        findUnique: jest.fn().mockResolvedValue({
          lockedAt: null,
          house: { lockedAt: new Date() },
        }),
      },
    };
    const svc = await buildService(prisma);
    await expect(svc.assertRoomUnlocked(ROOM_ID)).rejects.toThrow(
      ForbiddenException,
    );
  });
});

// ---------------------------------------------------------------------------
// getOwnerSubscription
// ---------------------------------------------------------------------------
describe('SubscriptionService.getOwnerSubscription()', () => {
  it('reports caps, active usage, per-room state, and occupancy', async () => {
    const prisma = {
      user: {
        findUniqueOrThrow: jest
          .fn()
          .mockResolvedValue({ tier: Tier.FREE, tierPaidThru: null }),
      },
      boardingHouse: {
        findMany: jest.fn().mockResolvedValue([
          {
            id: 'h1',
            name: 'A',
            lockedAt: null,
            rooms: [
              { id: 'r1', name: '101', lockedAt: null, tenancies: [{ id: 't1' }] },
              { id: 'r2', name: '102', lockedAt: null, tenancies: [] },
            ],
          },
          {
            id: 'h2',
            name: 'B',
            lockedAt: new Date(),
            rooms: [{ id: 'r3', name: '201', lockedAt: null, tenancies: [] }],
          },
        ]),
      },
    };
    const svc = await buildService(prisma);
    const result = await svc.getOwnerSubscription(OWNER_ID);

    expect(result.tier).toBe(Tier.FREE);
    expect(result.caps).toEqual({ houseCap: 1, roomCap: 5 });
    expect(result.usage.activeHouses).toBe(1); // h2 is locked
    expect(result.usage.totalHouses).toBe(2);
    expect(result.usage.houses[0]).toEqual({
      id: 'h1',
      name: 'A',
      locked: false,
      occupied: true, // r1 has a live tenancy
      activeRooms: 2,
      rooms: [
        { id: 'r1', name: '101', locked: false, occupied: true },
        { id: 'r2', name: '102', locked: false, occupied: false },
      ],
    });
    expect(result.usage.houses[1].occupied).toBe(false);
    expect(result.overCap).toBe(false);

    // The rooms query must fetch all non-archived rooms (locked + unlocked)
    // with a live-tenancy probe.
    const arg = prisma.boardingHouse.findMany.mock.calls[0][0];
    expect(arg.select.rooms.where).toEqual({ archivedAt: null });
    expect(arg.select.rooms.select.tenancies.where).toEqual({
      status: { in: [TenancyStatus.ACTIVE, TenancyStatus.INVITED] },
    });
  });

  it('flags overCap when an active house exceeds the room cap', async () => {
    const prisma = {
      user: {
        findUniqueOrThrow: jest
          .fn()
          .mockResolvedValue({ tier: Tier.FREE, tierPaidThru: null }),
      },
      boardingHouse: {
        findMany: jest.fn().mockResolvedValue([
          {
            id: 'h1',
            name: 'A',
            lockedAt: null,
            rooms: Array.from({ length: 6 }, (_, i) => ({
              id: `r${i}`,
              name: `${i}`,
              lockedAt: null,
              tenancies: [],
            })),
          },
        ]),
      },
    };
    const svc = await buildService(prisma);
    const result = await svc.getOwnerSubscription(OWNER_ID);
    expect(result.overCap).toBe(true); // 6 active rooms > FREE roomCap of 5
  });

  it('a locked room does not count toward activeRooms', async () => {
    const prisma = {
      user: {
        findUniqueOrThrow: jest
          .fn()
          .mockResolvedValue({ tier: Tier.FREE, tierPaidThru: null }),
      },
      boardingHouse: {
        findMany: jest.fn().mockResolvedValue([
          {
            id: 'h1',
            name: 'A',
            lockedAt: null,
            rooms: [
              { id: 'r1', name: '101', lockedAt: null, tenancies: [] },
              { id: 'r2', name: '102', lockedAt: new Date(), tenancies: [] },
            ],
          },
        ]),
      },
    };
    const svc = await buildService(prisma);
    const result = await svc.getOwnerSubscription(OWNER_ID);
    expect(result.usage.houses[0].activeRooms).toBe(1); // r2 locked
    expect(result.usage.houses[0].rooms[1].locked).toBe(true);
  });
});

// ---------------------------------------------------------------------------
// requestUpgrade
// ---------------------------------------------------------------------------
describe('SubscriptionService.requestUpgrade()', () => {
  it('rejects a request that is not a strict upgrade', async () => {
    const prisma = {
      user: {
        findUniqueOrThrow: jest
          .fn()
          .mockResolvedValue({ tier: Tier.PRO, name: 'Maria' }),
      },
    };
    const svc = await buildService(prisma);
    await expect(
      svc.requestUpgrade(OWNER_ID, { requestedTier: Tier.STANDARD }),
    ).rejects.toThrow(BadRequestException);
  });

  it('creates a request and notifies every admin when none is open', async () => {
    const create = jest.fn().mockResolvedValue({ id: 'req1' });
    const createMany = jest.fn().mockResolvedValue({ count: 1 });
    const prisma = {
      user: {
        findUniqueOrThrow: jest
          .fn()
          .mockResolvedValue({ tier: Tier.FREE, name: 'Maria' }),
        findMany: jest.fn().mockResolvedValue([{ id: 'admin1' }]),
      },
      upgradeRequest: { findFirst: jest.fn().mockResolvedValue(null), create },
      notification: { createMany },
    };
    const svc = await buildService(prisma);
    await svc.requestUpgrade(OWNER_ID, {
      requestedTier: Tier.STANDARD,
      note: 'pls',
    });

    expect(create.mock.calls[0][0].data).toMatchObject({
      ownerId: OWNER_ID,
      requestedTier: Tier.STANDARD,
      note: 'pls',
    });
    expect(createMany.mock.calls[0][0].data).toEqual([
      expect.objectContaining({ userId: 'admin1', type: 'UPGRADE_REQUESTED' }),
    ]);
  });

  it('reuses the open request instead of creating a duplicate', async () => {
    const update = jest.fn().mockResolvedValue({ id: 'req1' });
    const create = jest.fn();
    const prisma = {
      user: {
        findUniqueOrThrow: jest
          .fn()
          .mockResolvedValue({ tier: Tier.FREE, name: 'Maria' }),
        findMany: jest.fn().mockResolvedValue([]),
      },
      upgradeRequest: {
        findFirst: jest.fn().mockResolvedValue({ id: 'req1' }),
        update,
        create,
      },
      notification: { createMany: jest.fn() },
    };
    const svc = await buildService(prisma);
    await svc.requestUpgrade(OWNER_ID, { requestedTier: Tier.PRO });

    expect(update).toHaveBeenCalledTimes(1);
    expect(create).not.toHaveBeenCalled();
    expect(update.mock.calls[0][0].data).toEqual({
      requestedTier: Tier.PRO,
      note: null,
    });
  });
});
