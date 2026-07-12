import {
  BadRequestException,
  ConflictException,
  ForbiddenException,
  NotFoundException,
} from '@nestjs/common';
import { Test, TestingModule } from '@nestjs/testing';
import { Role, Tier, TenancyStatus } from '@prisma/client';
import { OwnerAuditAction } from '../common/audit';
import { NotificationType } from '../notifications/notification-types';
import { NotificationsService } from '../notifications/notifications.service';
import { PrismaService } from '../prisma/prisma.service';
import { SubscriptionService } from './subscription.service';

const OWNER_ID = 'owner-uuid';
const HOUSE_ID = 'house-uuid';
const ROOM_ID = 'room-uuid';

// Admin fan-out now routes through NotificationsService.create (typed +
// push/email delivery); a shared mock, reset per test, catches the emits.
const notifications = { create: jest.fn() };
beforeEach(() => notifications.create.mockReset());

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
      { provide: NotificationsService, useValue: notifications },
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
// lockHouse / unlockHouse
// ---------------------------------------------------------------------------
describe('SubscriptionService house lock/unlock', () => {
  // Minimal snapshot stub so the methods can return getOwnerSubscription().
  function snapshotStubs() {
    return {
      user: {
        findUniqueOrThrow: jest
          .fn()
          .mockResolvedValue({ tier: Tier.FREE, tierPaidThru: null }),
      },
    };
  }

  it('lockHouse: vacant house → sets lockedAt and returns the snapshot', async () => {
    const update = jest.fn().mockResolvedValue({});
    const prisma = {
      ...snapshotStubs(),
      boardingHouse: {
        findFirst: jest.fn().mockResolvedValue({ id: HOUSE_ID, rooms: [] }),
        update,
        findMany: jest.fn().mockResolvedValue([]),
      },
    };
    const svc = await buildService(prisma);
    const result = await svc.lockHouse(OWNER_ID, HOUSE_ID);

    expect(prisma.boardingHouse.findFirst).toHaveBeenCalledWith({
      where: { id: HOUSE_ID, ownerId: OWNER_ID },
      select: expect.objectContaining({ id: true, lockedAt: true }),
    });
    expect(update).toHaveBeenCalledWith({
      where: { id: HOUSE_ID },
      data: { lockedAt: expect.any(Date) },
    });
    expect(result.tier).toBe(Tier.FREE);
  });

  it('lockHouse: occupied house → ConflictException, no update', async () => {
    const update = jest.fn();
    const prisma = {
      boardingHouse: {
        findFirst: jest
          .fn()
          .mockResolvedValue({ id: HOUSE_ID, rooms: [{ id: 'r1' }] }),
        update,
      },
    };
    const svc = await buildService(prisma);
    await expect(svc.lockHouse(OWNER_ID, HOUSE_ID)).rejects.toThrow(
      ConflictException,
    );
    expect(update).not.toHaveBeenCalled();
  });

  it('lockHouse: not the owner → NotFoundException', async () => {
    const prisma = {
      boardingHouse: { findFirst: jest.fn().mockResolvedValue(null), update: jest.fn() },
    };
    const svc = await buildService(prisma);
    await expect(svc.lockHouse(OWNER_ID, HOUSE_ID)).rejects.toThrow(
      NotFoundException,
    );
  });

  it('unlockHouse: within cap → clears lockedAt', async () => {
    const update = jest.fn().mockResolvedValue({});
    const prisma = {
      ...snapshotStubs(),
      boardingHouse: {
        findFirst: jest
          .fn()
          .mockResolvedValue({ id: HOUSE_ID, lockedAt: new Date() }),
        count: jest.fn().mockResolvedValue(0), // 0 active → cap 1 has room
        update,
        findMany: jest.fn().mockResolvedValue([]),
      },
    };
    const svc = await buildService(prisma);
    await svc.unlockHouse(OWNER_ID, HOUSE_ID);
    expect(update).toHaveBeenCalledWith({
      where: { id: HOUSE_ID },
      data: { lockedAt: null },
    });
  });

  it('unlockHouse: would exceed cap → ForbiddenException, no update', async () => {
    const update = jest.fn();
    const prisma = {
      user: { findUniqueOrThrow: jest.fn().mockResolvedValue({ tier: Tier.FREE }) },
      boardingHouse: {
        findFirst: jest
          .fn()
          .mockResolvedValue({ id: HOUSE_ID, lockedAt: new Date() }),
        count: jest.fn().mockResolvedValue(1), // already 1 active, FREE cap = 1
        update,
      },
    };
    const svc = await buildService(prisma);
    await expect(svc.unlockHouse(OWNER_ID, HOUSE_ID)).rejects.toThrow(
      ForbiddenException,
    );
    expect(update).not.toHaveBeenCalled();
  });

  it('unlockHouse: already unlocked → no-op, no cap check', async () => {
    const count = jest.fn();
    const update = jest.fn();
    const prisma = {
      ...snapshotStubs(),
      boardingHouse: {
        findFirst: jest
          .fn()
          .mockResolvedValue({ id: HOUSE_ID, lockedAt: null }),
        count,
        update,
        findMany: jest.fn().mockResolvedValue([]),
      },
    };
    const svc = await buildService(prisma);
    await svc.unlockHouse(OWNER_ID, HOUSE_ID);
    expect(count).not.toHaveBeenCalled();
    expect(update).not.toHaveBeenCalled();
  });
});

// ---------------------------------------------------------------------------
// lockRoom / unlockRoom
// ---------------------------------------------------------------------------
describe('SubscriptionService room lock/unlock', () => {
  const ROOM_ID = 'room-uuid';

  it('lockRoom: vacant room → sets lockedAt', async () => {
    const update = jest.fn().mockResolvedValue({});
    const prisma = {
      user: { findUniqueOrThrow: jest.fn().mockResolvedValue({ tier: Tier.FREE, tierPaidThru: null }) },
      room: {
        findFirst: jest.fn().mockResolvedValue({ id: ROOM_ID, tenancies: [] }),
        update,
      },
      boardingHouse: { findMany: jest.fn().mockResolvedValue([]) },
    };
    const svc = await buildService(prisma);
    await svc.lockRoom(OWNER_ID, ROOM_ID);

    expect(prisma.room.findFirst).toHaveBeenCalledWith({
      where: { id: ROOM_ID, house: { ownerId: OWNER_ID } },
      select: expect.objectContaining({ id: true }),
    });
    expect(update).toHaveBeenCalledWith({
      where: { id: ROOM_ID },
      data: { lockedAt: expect.any(Date) },
    });
  });

  it('lockRoom: occupied room → ConflictException', async () => {
    const update = jest.fn();
    const prisma = {
      room: {
        findFirst: jest.fn().mockResolvedValue({ id: ROOM_ID, tenancies: [{ id: 't1' }] }),
        update,
      },
    };
    const svc = await buildService(prisma);
    await expect(svc.lockRoom(OWNER_ID, ROOM_ID)).rejects.toThrow(ConflictException);
    expect(update).not.toHaveBeenCalled();
  });

  it('lockRoom: not the owner → NotFoundException', async () => {
    const prisma = { room: { findFirst: jest.fn().mockResolvedValue(null), update: jest.fn() } };
    const svc = await buildService(prisma);
    await expect(svc.lockRoom(OWNER_ID, ROOM_ID)).rejects.toThrow(NotFoundException);
  });

  it('unlockRoom: within cap and house unlocked → clears lockedAt', async () => {
    const update = jest.fn().mockResolvedValue({});
    const prisma = {
      user: { findUniqueOrThrow: jest.fn().mockResolvedValue({ tier: Tier.FREE, tierPaidThru: null }) },
      room: {
        findFirst: jest.fn().mockResolvedValue({
          id: ROOM_ID, lockedAt: new Date(), houseId: HOUSE_ID,
          house: { lockedAt: null },
        }),
        count: jest.fn().mockResolvedValue(2), // 2 active rooms, FREE cap = 5
        update,
      },
      boardingHouse: { findMany: jest.fn().mockResolvedValue([]) },
    };
    const svc = await buildService(prisma);
    await svc.unlockRoom(OWNER_ID, ROOM_ID);
    expect(prisma.room.count).toHaveBeenCalledWith({
      where: { houseId: HOUSE_ID, archivedAt: null, lockedAt: null },
    });
    expect(update).toHaveBeenCalledWith({
      where: { id: ROOM_ID },
      data: { lockedAt: null },
    });
  });

  it('unlockRoom: parent house locked → ForbiddenException, no update', async () => {
    const update = jest.fn();
    const prisma = {
      room: {
        findFirst: jest.fn().mockResolvedValue({
          id: ROOM_ID, lockedAt: new Date(), houseId: HOUSE_ID,
          house: { lockedAt: new Date() },
        }),
        count: jest.fn(),
        update,
      },
    };
    const svc = await buildService(prisma);
    await expect(svc.unlockRoom(OWNER_ID, ROOM_ID)).rejects.toThrow(ForbiddenException);
    expect(update).not.toHaveBeenCalled();
  });

  it('unlockRoom: would exceed room cap → ForbiddenException', async () => {
    const update = jest.fn();
    const prisma = {
      user: { findUniqueOrThrow: jest.fn().mockResolvedValue({ tier: Tier.FREE }) },
      room: {
        findFirst: jest.fn().mockResolvedValue({
          id: ROOM_ID, lockedAt: new Date(), houseId: HOUSE_ID,
          house: { lockedAt: null },
        }),
        count: jest.fn().mockResolvedValue(5), // already 5 active, FREE cap = 5
        update,
      },
    };
    const svc = await buildService(prisma);
    await expect(svc.unlockRoom(OWNER_ID, ROOM_ID)).rejects.toThrow(ForbiddenException);
    expect(update).not.toHaveBeenCalled();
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

  it('creates a request and notifies every admin through the typed delivery path', async () => {
    const create = jest.fn().mockResolvedValue({ id: 'req1' });
    const prisma = {
      user: {
        findUniqueOrThrow: jest
          .fn()
          .mockResolvedValue({ tier: Tier.FREE, name: 'Maria' }),
        findMany: jest
          .fn()
          .mockResolvedValue([{ id: 'admin1' }, { id: 'admin2' }]),
      },
      upgradeRequest: { findFirst: jest.fn().mockResolvedValue(null), create },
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
    // One NotificationsService.create per admin — typed UPGRADE_REQUESTED,
    // riding the standard push/email fan-out (not a silent createMany).
    expect(notifications.create).toHaveBeenCalledTimes(2);
    expect(notifications.create).toHaveBeenCalledWith(
      expect.objectContaining({
        userId: 'admin1',
        type: 'UPGRADE_REQUESTED',
        title: 'Tier upgrade requested',
      }),
    );
    expect(notifications.create).toHaveBeenCalledWith(
      expect.objectContaining({ userId: 'admin2', type: 'UPGRADE_REQUESTED' }),
    );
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
    };
    const svc = await buildService(prisma);
    await svc.requestUpgrade(OWNER_ID, { requestedTier: Tier.PRO });

    expect(update).toHaveBeenCalledTimes(1);
    expect(create).not.toHaveBeenCalled();
    expect(update.mock.calls[0][0].data).toEqual({
      requestedTier: Tier.PRO,
      note: null,
    });
    expect(notifications.create).not.toHaveBeenCalled(); // no admins
  });
});

// ---------------------------------------------------------------------------
// requestDowngrade
// ---------------------------------------------------------------------------
describe('SubscriptionService.requestDowngrade()', () => {
  it('rejects a request that is not a strict downgrade', async () => {
    const prisma = {
      user: {
        findUniqueOrThrow: jest
          .fn()
          .mockResolvedValue({ tier: Tier.STANDARD, name: 'Maria' }),
      },
    };
    const svc = await buildService(prisma);
    await expect(
      svc.requestDowngrade(OWNER_ID, { requestedTier: Tier.PRO }),
    ).rejects.toThrow(ConflictException);
  });

  it('creates a request and notifies every admin through the typed delivery path', async () => {
    const create = jest.fn().mockResolvedValue({ id: 'req1' });
    const prisma = {
      user: {
        findUniqueOrThrow: jest
          .fn()
          .mockResolvedValue({ tier: Tier.PRO, name: 'Maria' }),
        findMany: jest
          .fn()
          .mockResolvedValue([{ id: 'admin1' }, { id: 'admin2' }]),
      },
      upgradeRequest: { findFirst: jest.fn().mockResolvedValue(null), create },
    };
    const svc = await buildService(prisma);
    await svc.requestDowngrade(OWNER_ID, {
      requestedTier: Tier.FREE,
      note: 'scaling back',
    });

    expect(create.mock.calls[0][0].data).toMatchObject({
      ownerId: OWNER_ID,
      requestedTier: Tier.FREE,
      note: 'scaling back',
    });
    expect(prisma.user.findMany).toHaveBeenCalledWith({
      where: { role: Role.ADMIN },
      select: { id: true },
    });
    expect(notifications.create).toHaveBeenCalledTimes(2);
    expect(notifications.create).toHaveBeenCalledWith(
      expect.objectContaining({
        userId: 'admin1',
        type: NotificationType.DOWNGRADE_REQUESTED,
        title: 'Tier downgrade requested',
      }),
    );
  });

  it('reuses the open request instead of creating a duplicate', async () => {
    const update = jest.fn().mockResolvedValue({ id: 'req1' });
    const create = jest.fn();
    const prisma = {
      user: {
        findUniqueOrThrow: jest
          .fn()
          .mockResolvedValue({ tier: Tier.STANDARD, name: 'Maria' }),
        findMany: jest.fn().mockResolvedValue([]),
      },
      upgradeRequest: {
        findFirst: jest.fn().mockResolvedValue({ id: 'req1' }),
        update,
        create,
      },
    };
    const svc = await buildService(prisma);
    await svc.requestDowngrade(OWNER_ID, { requestedTier: Tier.FREE });

    expect(update).toHaveBeenCalledTimes(1);
    expect(create).not.toHaveBeenCalled();
    expect(update.mock.calls[0][0].data).toEqual({
      requestedTier: Tier.FREE,
      note: null,
    });
  });
});

// ---------------------------------------------------------------------------
// cancelSubscription
// ---------------------------------------------------------------------------
describe('SubscriptionService.cancelSubscription()', () => {
  function makePrisma(owner: { tier: Tier; subscriptionCancelledAt: Date | null }) {
    const tx = {
      user: { update: jest.fn().mockResolvedValue({}) },
      auditLog: { create: jest.fn().mockResolvedValue({}) },
    };
    const prisma = {
      user: { findUniqueOrThrow: jest.fn().mockResolvedValue(owner) },
      $transaction: jest.fn(
        (cb: (txc: typeof tx) => Promise<unknown>) => cb(tx),
      ),
    };
    return { prisma, tx };
  }

  it('FREE owner → ConflictException, no transaction', async () => {
    const { prisma } = makePrisma({
      tier: Tier.FREE,
      subscriptionCancelledAt: null,
    });
    const svc = await buildService(prisma);
    await expect(svc.cancelSubscription(OWNER_ID)).rejects.toThrow(
      ConflictException,
    );
    expect(prisma.$transaction).not.toHaveBeenCalled();
  });

  it('already cancelled → ConflictException', async () => {
    const { prisma } = makePrisma({
      tier: Tier.STANDARD,
      subscriptionCancelledAt: new Date(),
    });
    const svc = await buildService(prisma);
    await expect(svc.cancelSubscription(OWNER_ID)).rejects.toThrow(
      ConflictException,
    );
    expect(prisma.$transaction).not.toHaveBeenCalled();
  });

  it('active subscription → sets subscriptionCancelledAt, audits, notifies admins, returns snapshot', async () => {
    const { prisma, tx } = makePrisma({
      tier: Tier.STANDARD,
      subscriptionCancelledAt: null,
    });
    (prisma as unknown as { user: { findMany: jest.Mock } }).user.findMany =
      jest.fn().mockResolvedValue([{ id: 'admin1' }]);
    const svc = await buildService(prisma);
    const snapshot = { tier: Tier.FREE };
    jest.spyOn(svc, 'getOwnerSubscription').mockResolvedValue(snapshot as never);

    const result = await svc.cancelSubscription(OWNER_ID);

    expect(tx.user.update).toHaveBeenCalledWith({
      where: { id: OWNER_ID },
      data: { subscriptionCancelledAt: expect.any(Date) },
    });
    const auditArg = tx.auditLog.create.mock.calls[0][0] as {
      data: { action: string; targetType: string; targetId: string };
    };
    expect(auditArg.data.action).toBe(OwnerAuditAction.CANCEL_SUBSCRIPTION);
    expect(auditArg.data.targetType).toBe('User');
    expect(auditArg.data.targetId).toBe(OWNER_ID);
    expect(notifications.create).toHaveBeenCalledWith(
      expect.objectContaining({
        userId: 'admin1',
        type: NotificationType.SUBSCRIPTION_CANCELLED,
      }),
    );
    expect(result).toBe(snapshot);
  });
});

// ---------------------------------------------------------------------------
// resumeSubscription
// ---------------------------------------------------------------------------
describe('SubscriptionService.resumeSubscription()', () => {
  function makePrisma(subscriptionCancelledAt: Date | null) {
    const tx = {
      user: { update: jest.fn().mockResolvedValue({}) },
      auditLog: { create: jest.fn().mockResolvedValue({}) },
    };
    const prisma = {
      user: {
        findUniqueOrThrow: jest
          .fn()
          .mockResolvedValue({ subscriptionCancelledAt }),
      },
      $transaction: jest.fn(
        (cb: (txc: typeof tx) => Promise<unknown>) => cb(tx),
      ),
    };
    return { prisma, tx };
  }

  it('not cancelled → ConflictException, no transaction', async () => {
    const { prisma } = makePrisma(null);
    const svc = await buildService(prisma);
    await expect(svc.resumeSubscription(OWNER_ID)).rejects.toThrow(
      ConflictException,
    );
    expect(prisma.$transaction).not.toHaveBeenCalled();
  });

  it('pending cancellation → clears subscriptionCancelledAt, audits, returns snapshot', async () => {
    const { prisma, tx } = makePrisma(new Date());
    const svc = await buildService(prisma);
    const snapshot = { tier: Tier.STANDARD };
    jest.spyOn(svc, 'getOwnerSubscription').mockResolvedValue(snapshot as never);

    const result = await svc.resumeSubscription(OWNER_ID);

    expect(tx.user.update).toHaveBeenCalledWith({
      where: { id: OWNER_ID },
      data: { subscriptionCancelledAt: null },
    });
    const auditArg = tx.auditLog.create.mock.calls[0][0] as {
      data: { action: string };
    };
    expect(auditArg.data.action).toBe(OwnerAuditAction.RESUME_SUBSCRIPTION);
    expect(result).toBe(snapshot);
  });
});

// ---------------------------------------------------------------------------
// autoDowngradeOwner
// ---------------------------------------------------------------------------
describe('SubscriptionService.autoDowngradeOwner()', () => {
  function makePrisma(fromTier: Tier) {
    const tx = { user: { update: jest.fn().mockResolvedValue({}) } };
    const prisma = {
      user: { findUniqueOrThrow: jest.fn().mockResolvedValue({ tier: fromTier }) },
      $transaction: jest.fn(
        (cb: (txc: typeof tx) => Promise<unknown>) => cb(tx),
      ),
      auditLog: { create: jest.fn().mockResolvedValue({}) },
    };
    return { prisma, tx };
  }

  it('no locked units → downgrades to FREE with no extra sentence in the notification', async () => {
    const { prisma, tx } = makePrisma(Tier.STANDARD);
    const svc = await buildService(prisma);
    const lockSummary = {
      lockedHouseIds: [],
      lockedRoomIds: [],
      skippedOccupiedHouseIds: [],
      skippedOccupiedRoomIds: [],
      stillOverCap: false,
    };
    jest.spyOn(svc, 'autoLockOverCap').mockResolvedValue(lockSummary);

    const result = await svc.autoDowngradeOwner(OWNER_ID);

    expect(tx.user.update).toHaveBeenCalledWith({
      where: { id: OWNER_ID },
      data: { tier: Tier.FREE, tierPaidThru: null, subscriptionCancelledAt: null },
    });
    const auditArg = (prisma.auditLog.create as jest.Mock).mock.calls[0][0] as {
      data: { action: string; metadata: Record<string, unknown> };
    };
    expect(auditArg.data.action).toBe(OwnerAuditAction.AUTO_DOWNGRADE);
    expect(auditArg.data.metadata).toMatchObject({
      fromTier: Tier.STANDARD,
      toTier: Tier.FREE,
      system: true,
      ...lockSummary,
    });
    expect(notifications.create).toHaveBeenCalledWith({
      userId: OWNER_ID,
      type: NotificationType.SUBSCRIPTION_ENDED,
      title: 'Your subscription has ended',
      body: 'Your subscription has ended — your plan is now Free.',
    });
    expect(result).toBe(lockSummary);
  });

  it('locked units → notification body adds the plural locked-unit sentence', async () => {
    const { prisma } = makePrisma(Tier.PRO);
    const svc = await buildService(prisma);
    const lockSummary = {
      lockedHouseIds: ['h1'],
      lockedRoomIds: ['r1'],
      skippedOccupiedHouseIds: [],
      skippedOccupiedRoomIds: [],
      stillOverCap: true,
    };
    jest.spyOn(svc, 'autoLockOverCap').mockResolvedValue(lockSummary);

    await svc.autoDowngradeOwner(OWNER_ID);

    expect(notifications.create).toHaveBeenCalledWith({
      userId: OWNER_ID,
      type: NotificationType.SUBSCRIPTION_ENDED,
      title: 'Your subscription has ended',
      body:
        "Your subscription has ended — your plan is now Free. 2 vacant units over the Free plan's limit were locked.",
    });
  });
});

// ---------------------------------------------------------------------------
// autoLockOverCap
// ---------------------------------------------------------------------------
describe('SubscriptionService.autoLockOverCap()', () => {
  it('finite houseCap: locks the vacant overflow house, skips the occupied one', async () => {
    const houseUpdate = jest.fn().mockResolvedValue({});
    const prisma = {
      user: { findUniqueOrThrow: jest.fn().mockResolvedValue({ tier: Tier.FREE }) },
      boardingHouse: {
        findMany: jest.fn().mockImplementation((args: { select?: { rooms?: unknown } }) => {
          if (args.select?.rooms) {
            // House-lock pass: 3 houses, houseCap = 1 → 2 overflow (oldest-first).
            return Promise.resolve([
              { id: 'h1', rooms: [] },
              { id: 'h2', rooms: [] }, // vacant overflow → locked
              { id: 'h3', rooms: [{ id: 'r-occupied' }] }, // occupied overflow → skipped
            ]);
          }
          // Room-lock pass's "still unlocked houses" query — none, to isolate this test.
          return Promise.resolve([]);
        }),
        update: houseUpdate,
      },
    };
    const svc = await buildService(prisma);
    jest
      .spyOn(svc, 'getOwnerSubscription')
      .mockResolvedValue({ overCap: true } as never);

    const result = await svc.autoLockOverCap(OWNER_ID);

    expect(houseUpdate).toHaveBeenCalledTimes(1);
    expect(houseUpdate).toHaveBeenCalledWith({
      where: { id: 'h2' },
      data: { lockedAt: expect.any(Date) },
    });
    expect(result).toEqual({
      lockedHouseIds: ['h2'],
      lockedRoomIds: [],
      skippedOccupiedHouseIds: ['h3'],
      skippedOccupiedRoomIds: [],
      stillOverCap: true,
    });
  });

  it('houseCap === null (PRO) → skips the house-lock pass entirely', async () => {
    const findMany = jest.fn();
    const prisma = {
      user: { findUniqueOrThrow: jest.fn().mockResolvedValue({ tier: Tier.PRO }) },
      boardingHouse: { findMany, update: jest.fn() },
    };
    const svc = await buildService(prisma);
    jest
      .spyOn(svc, 'getOwnerSubscription')
      .mockResolvedValue({ overCap: false } as never);

    const result = await svc.autoLockOverCap(OWNER_ID);

    expect(findMany).not.toHaveBeenCalled();
    expect(result).toEqual({
      lockedHouseIds: [],
      lockedRoomIds: [],
      skippedOccupiedHouseIds: [],
      skippedOccupiedRoomIds: [],
      stillOverCap: false,
    });
  });

  it('finite roomCap: locks the vacant overflow room, skips the occupied one', async () => {
    const roomUpdate = jest.fn().mockResolvedValue({});
    const rooms = [
      { id: 'r1', tenancies: [] },
      { id: 'r2', tenancies: [] },
      { id: 'r3', tenancies: [] },
      { id: 'r4', tenancies: [] },
      { id: 'r5', tenancies: [] },
      { id: 'r6', tenancies: [] }, // vacant overflow (roomCap = 5) → locked
      { id: 'r7', tenancies: [{ id: 't1' }] }, // occupied overflow → skipped
    ];
    const prisma = {
      user: { findUniqueOrThrow: jest.fn().mockResolvedValue({ tier: Tier.FREE }) },
      boardingHouse: {
        // Only one house, within houseCap → house-lock pass is a no-op.
        findMany: jest.fn().mockImplementation((args: { select?: { rooms?: unknown } }) => {
          if (args.select?.rooms) {
            return Promise.resolve([{ id: 'h1', rooms: [] }]);
          }
          return Promise.resolve([{ id: 'h1' }]);
        }),
        update: jest.fn(),
      },
      room: {
        findMany: jest.fn().mockResolvedValue(rooms),
        update: roomUpdate,
      },
    };
    const svc = await buildService(prisma);
    jest
      .spyOn(svc, 'getOwnerSubscription')
      .mockResolvedValue({ overCap: true } as never);

    const result = await svc.autoLockOverCap(OWNER_ID);

    expect(prisma.room.findMany).toHaveBeenCalledWith({
      where: { houseId: 'h1', archivedAt: null, lockedAt: null },
      orderBy: { createdAt: 'asc' },
      select: expect.objectContaining({ id: true }),
    });
    expect(roomUpdate).toHaveBeenCalledTimes(1);
    expect(roomUpdate).toHaveBeenCalledWith({
      where: { id: 'r6' },
      data: { lockedAt: expect.any(Date) },
    });
    expect(result.lockedRoomIds).toEqual(['r6']);
    expect(result.skippedOccupiedRoomIds).toEqual(['r7']);
    expect(result.lockedHouseIds).toEqual([]);
  });
});

// ---------------------------------------------------------------------------
// adminLockHouse / adminUnlockHouse
// ---------------------------------------------------------------------------
describe('SubscriptionService.adminLockHouse()', () => {
  it('not found → NotFoundException', async () => {
    const prisma = {
      boardingHouse: { findUnique: jest.fn().mockResolvedValue(null) },
    };
    const svc = await buildService(prisma);
    await expect(svc.adminLockHouse(HOUSE_ID)).rejects.toThrow(
      NotFoundException,
    );
  });

  it('already locked → ConflictException', async () => {
    const prisma = {
      boardingHouse: {
        findUnique: jest
          .fn()
          .mockResolvedValue({ id: HOUSE_ID, lockedAt: new Date(), rooms: [] }),
      },
    };
    const svc = await buildService(prisma);
    await expect(svc.adminLockHouse(HOUSE_ID)).rejects.toThrow(
      ConflictException,
    );
  });

  it('occupied → ConflictException, no update', async () => {
    const update = jest.fn();
    const prisma = {
      boardingHouse: {
        findUnique: jest.fn().mockResolvedValue({
          id: HOUSE_ID,
          lockedAt: null,
          rooms: [{ id: 'r1' }],
        }),
        update,
      },
    };
    const svc = await buildService(prisma);
    await expect(svc.adminLockHouse(HOUSE_ID)).rejects.toThrow(
      ConflictException,
    );
    expect(update).not.toHaveBeenCalled();
  });

  it('vacant + unlocked → locks and returns the house summary', async () => {
    const update = jest.fn().mockResolvedValue({
      id: HOUSE_ID,
      name: 'A',
      ownerId: OWNER_ID,
      lockedAt: new Date(),
    });
    const prisma = {
      boardingHouse: {
        findUnique: jest.fn().mockResolvedValue({
          id: HOUSE_ID,
          name: 'A',
          ownerId: OWNER_ID,
          lockedAt: null,
          rooms: [],
        }),
        update,
      },
    };
    const svc = await buildService(prisma);
    const result = await svc.adminLockHouse(HOUSE_ID);

    expect(update).toHaveBeenCalledWith({
      where: { id: HOUSE_ID },
      data: { lockedAt: expect.any(Date) },
      select: { id: true, name: true, ownerId: true, lockedAt: true },
    });
    expect(result.ownerId).toBe(OWNER_ID);
  });
});

describe('SubscriptionService.adminUnlockHouse()', () => {
  it('not found → NotFoundException', async () => {
    const prisma = {
      boardingHouse: { findUnique: jest.fn().mockResolvedValue(null) },
    };
    const svc = await buildService(prisma);
    await expect(svc.adminUnlockHouse(HOUSE_ID)).rejects.toThrow(
      NotFoundException,
    );
  });

  it('already unlocked → ConflictException', async () => {
    const prisma = {
      boardingHouse: {
        findUnique: jest
          .fn()
          .mockResolvedValue({ id: HOUSE_ID, ownerId: OWNER_ID, lockedAt: null }),
      },
    };
    const svc = await buildService(prisma);
    await expect(svc.adminUnlockHouse(HOUSE_ID)).rejects.toThrow(
      ConflictException,
    );
  });

  it('would exceed the owner plan cap → ForbiddenException, no update', async () => {
    const update = jest.fn();
    const prisma = {
      boardingHouse: {
        findUnique: jest.fn().mockResolvedValue({
          id: HOUSE_ID,
          ownerId: OWNER_ID,
          lockedAt: new Date(),
        }),
        count: jest.fn().mockResolvedValue(1), // FREE cap = 1, already 1 active
        update,
      },
      user: { findUniqueOrThrow: jest.fn().mockResolvedValue({ tier: Tier.FREE }) },
    };
    const svc = await buildService(prisma);
    await expect(svc.adminUnlockHouse(HOUSE_ID)).rejects.toThrow(
      ForbiddenException,
    );
    expect(update).not.toHaveBeenCalled();
  });

  it('within cap → unlocks and returns the house summary', async () => {
    const update = jest.fn().mockResolvedValue({
      id: HOUSE_ID,
      name: 'A',
      ownerId: OWNER_ID,
      lockedAt: null,
    });
    const prisma = {
      boardingHouse: {
        findUnique: jest.fn().mockResolvedValue({
          id: HOUSE_ID,
          ownerId: OWNER_ID,
          lockedAt: new Date(),
        }),
        count: jest.fn().mockResolvedValue(0), // FREE cap = 1, room to spare
        update,
      },
      user: { findUniqueOrThrow: jest.fn().mockResolvedValue({ tier: Tier.FREE }) },
    };
    const svc = await buildService(prisma);
    await svc.adminUnlockHouse(HOUSE_ID);

    expect(update).toHaveBeenCalledWith({
      where: { id: HOUSE_ID },
      data: { lockedAt: null },
      select: { id: true, name: true, ownerId: true, lockedAt: true },
    });
  });
});

// ---------------------------------------------------------------------------
// adminLockRoom / adminUnlockRoom
// ---------------------------------------------------------------------------
describe('SubscriptionService.adminLockRoom()', () => {
  it('not found → NotFoundException', async () => {
    const prisma = { room: { findUnique: jest.fn().mockResolvedValue(null) } };
    const svc = await buildService(prisma);
    await expect(svc.adminLockRoom(ROOM_ID)).rejects.toThrow(
      NotFoundException,
    );
  });

  it('already locked → ConflictException', async () => {
    const prisma = {
      room: {
        findUnique: jest.fn().mockResolvedValue({
          id: ROOM_ID,
          lockedAt: new Date(),
          house: { ownerId: OWNER_ID },
          tenancies: [],
        }),
      },
    };
    const svc = await buildService(prisma);
    await expect(svc.adminLockRoom(ROOM_ID)).rejects.toThrow(
      ConflictException,
    );
  });

  it('occupied → ConflictException, no update', async () => {
    const update = jest.fn();
    const prisma = {
      room: {
        findUnique: jest.fn().mockResolvedValue({
          id: ROOM_ID,
          lockedAt: null,
          house: { ownerId: OWNER_ID },
          tenancies: [{ id: 't1' }],
        }),
        update,
      },
    };
    const svc = await buildService(prisma);
    await expect(svc.adminLockRoom(ROOM_ID)).rejects.toThrow(
      ConflictException,
    );
    expect(update).not.toHaveBeenCalled();
  });

  it('vacant + unlocked → locks and includes the owner id from the parent house', async () => {
    const update = jest.fn().mockResolvedValue({
      id: ROOM_ID,
      name: '101',
      houseId: HOUSE_ID,
      lockedAt: new Date(),
    });
    const prisma = {
      room: {
        findUnique: jest.fn().mockResolvedValue({
          id: ROOM_ID,
          name: '101',
          houseId: HOUSE_ID,
          lockedAt: null,
          house: { ownerId: OWNER_ID },
          tenancies: [],
        }),
        update,
      },
    };
    const svc = await buildService(prisma);
    const result = await svc.adminLockRoom(ROOM_ID);

    expect(update).toHaveBeenCalledWith({
      where: { id: ROOM_ID },
      data: { lockedAt: expect.any(Date) },
      select: { id: true, name: true, houseId: true, lockedAt: true },
    });
    expect(result.ownerId).toBe(OWNER_ID);
  });
});

describe('SubscriptionService.adminUnlockRoom()', () => {
  it('not found → NotFoundException', async () => {
    const prisma = { room: { findUnique: jest.fn().mockResolvedValue(null) } };
    const svc = await buildService(prisma);
    await expect(svc.adminUnlockRoom(ROOM_ID)).rejects.toThrow(
      NotFoundException,
    );
  });

  it('already unlocked → ConflictException', async () => {
    const prisma = {
      room: {
        findUnique: jest.fn().mockResolvedValue({
          id: ROOM_ID,
          lockedAt: null,
          house: { ownerId: OWNER_ID, lockedAt: null },
        }),
      },
    };
    const svc = await buildService(prisma);
    await expect(svc.adminUnlockRoom(ROOM_ID)).rejects.toThrow(
      ConflictException,
    );
  });

  it("parent house locked → ForbiddenException ('unlock the house first'), no update", async () => {
    const update = jest.fn();
    const prisma = {
      room: {
        findUnique: jest.fn().mockResolvedValue({
          id: ROOM_ID,
          houseId: HOUSE_ID,
          lockedAt: new Date(),
          house: { ownerId: OWNER_ID, lockedAt: new Date() },
        }),
        update,
      },
    };
    const svc = await buildService(prisma);
    await expect(svc.adminUnlockRoom(ROOM_ID)).rejects.toThrow(
      ForbiddenException,
    );
    expect(update).not.toHaveBeenCalled();
  });

  it('would exceed the per-house room cap → ForbiddenException, no update', async () => {
    const update = jest.fn();
    const prisma = {
      room: {
        findUnique: jest.fn().mockResolvedValue({
          id: ROOM_ID,
          houseId: HOUSE_ID,
          lockedAt: new Date(),
          house: { ownerId: OWNER_ID, lockedAt: null },
        }),
        count: jest.fn().mockResolvedValue(5), // FREE room cap = 5, already full
        update,
      },
      user: { findUniqueOrThrow: jest.fn().mockResolvedValue({ tier: Tier.FREE }) },
    };
    const svc = await buildService(prisma);
    await expect(svc.adminUnlockRoom(ROOM_ID)).rejects.toThrow(
      ForbiddenException,
    );
    expect(update).not.toHaveBeenCalled();
  });

  it('within cap and house unlocked → unlocks and includes the owner id', async () => {
    const update = jest.fn().mockResolvedValue({
      id: ROOM_ID,
      name: '101',
      houseId: HOUSE_ID,
      lockedAt: null,
    });
    const prisma = {
      room: {
        findUnique: jest.fn().mockResolvedValue({
          id: ROOM_ID,
          name: '101',
          houseId: HOUSE_ID,
          lockedAt: new Date(),
          house: { ownerId: OWNER_ID, lockedAt: null },
        }),
        count: jest.fn().mockResolvedValue(2), // FREE room cap = 5, room to spare
        update,
      },
      user: { findUniqueOrThrow: jest.fn().mockResolvedValue({ tier: Tier.FREE }) },
    };
    const svc = await buildService(prisma);
    const result = await svc.adminUnlockRoom(ROOM_ID);

    expect(update).toHaveBeenCalledWith({
      where: { id: ROOM_ID },
      data: { lockedAt: null },
      select: { id: true, name: true, houseId: true, lockedAt: true },
    });
    expect(result.ownerId).toBe(OWNER_ID);
  });
});
