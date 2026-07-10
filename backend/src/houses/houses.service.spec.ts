import { ConflictException, ForbiddenException } from '@nestjs/common';
import { Test, TestingModule } from '@nestjs/testing';
import { Prisma } from '@prisma/client';
import { PrismaService } from '../prisma/prisma.service';
import { SubscriptionService } from '../subscription/subscription.service';
import { HousesService } from './houses.service';

const OWNER_ID = 'owner-uuid';
const HOUSE_ID = 'house-uuid';

function buildHouse(lockedAt: Date | null) {
  return { id: HOUSE_ID, ownerId: OWNER_ID, name: 'H', lockedAt };
}

async function buildService(
  prismaMock: object,
  subscriptionMock: object,
): Promise<HousesService> {
  const module: TestingModule = await Test.createTestingModule({
    providers: [
      HousesService,
      { provide: PrismaService, useValue: prismaMock },
      { provide: SubscriptionService, useValue: subscriptionMock },
    ],
  }).compile();
  return module.get<HousesService>(HousesService);
}

describe('HousesService.overview()', () => {
  // A house row as Prisma returns it from the `overview` include: each room
  // carries its occupying tenancies (with active-guest counts) that the
  // service folds into `occupied` / `occupiedSlots` — guests take a slot.
  function houseWithRooms() {
    return {
      id: HOUSE_ID,
      ownerId: OWNER_ID,
      name: 'Sunrise',
      address: '123 Mabini St',
      lockedAt: null,
      rooms: [
        // 1 tenancy hosting 1 active guest → 2 occupied slots
        { id: 'r1', name: 'A1', capacity: 2, tenancies: [{ _count: { guests: 1 } }] },
        { id: 'r2', name: 'A2', capacity: 3, tenancies: [] },
      ],
    };
  }

  it('scopes the query to the caller and excludes archived/locked rooms', async () => {
    const findMany = jest.fn().mockResolvedValue([]);
    const prisma = { boardingHouse: { findMany } };
    const svc = await buildService(prisma, {});

    await svc.overview(OWNER_ID);

    const calls = findMany.mock.calls as Prisma.BoardingHouseFindManyArgs[][];
    const arg = calls[0][0];
    expect(arg.where).toEqual({ ownerId: OWNER_ID }); // only my houses
    // Nested rooms filter mirrors the room-list endpoint + non-locked.
    const rooms = (arg.include as { rooms: { where: unknown } }).rooms;
    expect(rooms.where).toEqual({
      archivedAt: null,
      lockedAt: null,
    });
  });

  it('nests rooms and derives occupancy counts from tenancies + active guests', async () => {
    const findMany = jest.fn().mockResolvedValue([houseWithRooms()]);
    const prisma = { boardingHouse: { findMany } };
    const svc = await buildService(prisma, {});

    const [house] = await svc.overview(OWNER_ID);

    expect(house.id).toBe(HOUSE_ID);
    expect(house.roomCount).toBe(2);
    expect(house.totalCapacity).toBe(5); // 2 + 3
    expect(house.occupiedSlots).toBe(2); // (1 tenancy + 1 guest) + 0
    expect(house.rooms).toHaveLength(2);
    // Each room keeps its fields, gains `occupied`, and drops the raw rows.
    expect(house.rooms[0]).toMatchObject({
      id: 'r1',
      name: 'A1',
      capacity: 2,
      occupied: 2,
    });
    expect(house.rooms[0]).not.toHaveProperty('tenancies');
  });

  it('list() sums occupiedSlots with guests included (same definition as overview)', async () => {
    const findMany = jest.fn().mockResolvedValue([
      {
        id: HOUSE_ID,
        ownerId: OWNER_ID,
        name: 'Sunrise',
        rooms: [
          { capacity: 2, tenancies: [{ _count: { guests: 1 } }] },
          { capacity: 3, tenancies: [{ _count: { guests: 0 } }] },
        ],
      },
    ]);
    const prisma = { boardingHouse: { findMany } };
    const svc = await buildService(prisma, {});

    const [house] = await svc.list(OWNER_ID);

    expect(house.roomCount).toBe(2);
    expect(house.totalCapacity).toBe(5);
    expect(house.occupiedSlots).toBe(3); // (1+1) + (1+0)
  });

  it('returns an empty list when the owner has no houses', async () => {
    const findMany = jest.fn().mockResolvedValue([]);
    const prisma = { boardingHouse: { findMany } };
    const svc = await buildService(prisma, {});

    await expect(svc.overview(OWNER_ID)).resolves.toEqual([]);
  });
});

describe('HousesService.archive()', () => {
  /** prisma mock where the tx client counts `tenancies`/`guests` occupants. */
  function archiveMocks(opts: {
    archivedAt?: Date | null;
    tenancies?: number;
    guests?: number;
  }) {
    const updated = {
      ...buildHouse(null),
      archivedAt: new Date(),
    };
    const tx = {
      tenancy: { count: jest.fn().mockResolvedValue(opts.tenancies ?? 0) },
      guest: { count: jest.fn().mockResolvedValue(opts.guests ?? 0) },
      boardingHouse: { update: jest.fn().mockResolvedValue(updated) },
      auditLog: { create: jest.fn().mockResolvedValue({}) },
    };
    const prisma = {
      boardingHouse: {
        findFirst: jest.fn().mockResolvedValue({
          ...buildHouse(null),
          archivedAt: opts.archivedAt ?? null,
        }),
      },
      $transaction: jest.fn((cb: (t: typeof tx) => unknown) => cb(tx)),
    };
    return { prisma, tx, updated };
  }

  it('empty house → sets archivedAt and writes an ARCHIVE_HOUSE audit row atomically', async () => {
    const { prisma, tx, updated } = archiveMocks({});
    const svc = await buildService(prisma, {});

    const result = await svc.archive(OWNER_ID, HOUSE_ID);

    expect(tx.boardingHouse.update).toHaveBeenCalledWith({
      where: { id: HOUSE_ID },
      data: { archivedAt: expect.any(Date) as Date },
    });
    expect(tx.auditLog.create).toHaveBeenCalledWith({
      data: expect.objectContaining({
        actorId: OWNER_ID,
        action: 'ARCHIVE_HOUSE',
        targetType: 'BoardingHouse',
        targetId: HOUSE_ID,
      }) as object,
    });
    expect(result).toBe(updated);
  });

  it('already-archived house → 409 "already archived" without opening a transaction', async () => {
    const { prisma, tx } = archiveMocks({ archivedAt: new Date() });
    const svc = await buildService(prisma, {});

    await expect(svc.archive(OWNER_ID, HOUSE_ID)).rejects.toThrow(
      'House is already archived',
    );
    expect(prisma.$transaction).not.toHaveBeenCalled();
    expect(tx.boardingHouse.update).not.toHaveBeenCalled();
  });

  it('occupying tenancy anywhere in the house → 409 and no update/audit', async () => {
    const { prisma, tx } = archiveMocks({ tenancies: 1 });
    const svc = await buildService(prisma, {});

    await expect(svc.archive(OWNER_ID, HOUSE_ID)).rejects.toThrow(
      ConflictException,
    );
    expect(tx.boardingHouse.update).not.toHaveBeenCalled();
    expect(tx.auditLog.create).not.toHaveBeenCalled();
  });

  it('active guest counts as an occupant too (same definition as create-tenancy)', async () => {
    const { prisma, tx } = archiveMocks({ tenancies: 0, guests: 1 });
    const svc = await buildService(prisma, {});

    await expect(svc.archive(OWNER_ID, HOUSE_ID)).rejects.toThrow(
      /Move out all tenants and guests/,
    );
    expect(tx.boardingHouse.update).not.toHaveBeenCalled();
  });

  it("another owner's house → 404 from assertOwned", async () => {
    const prisma = {
      boardingHouse: { findFirst: jest.fn().mockResolvedValue(null) },
      $transaction: jest.fn(),
    };
    const svc = await buildService(prisma, {});

    await expect(svc.archive(OWNER_ID, HOUSE_ID)).rejects.toThrow(
      'Boarding house not found',
    );
    expect(prisma.$transaction).not.toHaveBeenCalled();
  });
});

describe('HousesService.lock()', () => {
  it('unlocked house → sets lockedAt and returns updated', async () => {
    const updated = buildHouse(new Date());
    const prisma = {
      boardingHouse: {
        findFirst: jest.fn().mockResolvedValue(buildHouse(null)),
        update: jest.fn().mockResolvedValue(updated),
      },
    };
    const svc = await buildService(prisma, {});
    const result = await svc.lock(OWNER_ID, HOUSE_ID);
    expect(prisma.boardingHouse.update).toHaveBeenCalledWith({
      where: { id: HOUSE_ID },
      data: { lockedAt: expect.any(Date) as Date },
    });
    expect(result).toBe(updated);
  });

  it('already-locked house → idempotent no-op (no update), returns house', async () => {
    const locked = buildHouse(new Date());
    const prisma = {
      boardingHouse: {
        findFirst: jest.fn().mockResolvedValue(locked),
        update: jest.fn(),
      },
    };
    const svc = await buildService(prisma, {});
    const result = await svc.lock(OWNER_ID, HOUSE_ID);
    expect(prisma.boardingHouse.update).not.toHaveBeenCalled();
    expect(result).toBe(locked);
  });
});

describe('HousesService.unlock()', () => {
  it('locked house within cap → clears lockedAt', async () => {
    const updated = buildHouse(null);
    const prisma = {
      boardingHouse: {
        findFirst: jest.fn().mockResolvedValue(buildHouse(new Date())),
        update: jest.fn().mockResolvedValue(updated),
      },
    };
    const subscription = {
      assertCanAddHouse: jest.fn().mockResolvedValue(undefined),
    };
    const svc = await buildService(prisma, subscription);
    const result = await svc.unlock(OWNER_ID, HOUSE_ID);
    expect(subscription.assertCanAddHouse).toHaveBeenCalledWith(OWNER_ID);
    expect(prisma.boardingHouse.update).toHaveBeenCalledWith({
      where: { id: HOUSE_ID },
      data: { lockedAt: null },
    });
    expect(result).toBe(updated);
  });

  it('locked house over cap → throws and does not clear lockedAt', async () => {
    const prisma = {
      boardingHouse: {
        findFirst: jest.fn().mockResolvedValue(buildHouse(new Date())),
        update: jest.fn(),
      },
    };
    const subscription = {
      assertCanAddHouse: jest
        .fn()
        .mockRejectedValue(new ForbiddenException('over cap')),
    };
    const svc = await buildService(prisma, subscription);
    await expect(svc.unlock(OWNER_ID, HOUSE_ID)).rejects.toThrow(
      ForbiddenException,
    );
    expect(prisma.boardingHouse.update).not.toHaveBeenCalled();
  });

  it('already-unlocked house → idempotent no-op (no cap check, no update)', async () => {
    const unlocked = buildHouse(null);
    const prisma = {
      boardingHouse: {
        findFirst: jest.fn().mockResolvedValue(unlocked),
        update: jest.fn(),
      },
    };
    const subscription = { assertCanAddHouse: jest.fn() };
    const svc = await buildService(prisma, subscription);
    const result = await svc.unlock(OWNER_ID, HOUSE_ID);
    expect(subscription.assertCanAddHouse).not.toHaveBeenCalled();
    expect(prisma.boardingHouse.update).not.toHaveBeenCalled();
    expect(result).toBe(unlocked);
  });
});
