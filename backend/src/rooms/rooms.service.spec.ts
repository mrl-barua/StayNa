import { ConflictException, ForbiddenException, NotFoundException } from '@nestjs/common';
import { Test, TestingModule } from '@nestjs/testing';
import { Prisma } from '@prisma/client';
import { HousesService } from '../houses/houses.service';
import { PrismaService } from '../prisma/prisma.service';
import { SubscriptionService } from '../subscription/subscription.service';
import { RoomsService } from './rooms.service';

const p2002 = () =>
  new Prisma.PrismaClientKnownRequestError(
    'Unique constraint failed on the fields: (`houseId`,`name`)',
    { code: 'P2002', clientVersion: 'test' },
  );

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

describe('RoomsService.vacancies()', () => {
  const TENANT_ID = 'tenant-user-uuid';
  const MY_OWNER = 'my-owner-uuid';
  const MY_ROOM = 'my-room-uuid';

  const myTenancy = () => ({
    roomId: MY_ROOM,
    room: { house: { ownerId: MY_OWNER } },
  });

  /** Room row as returned with the OCCUPANT_TENANCIES include: one entry per
   *  occupying tenancy carrying its active-guest count. */
  function vacancyRoom(overrides: {
    id: string;
    capacity: number;
    tenancies: number[]; // guests per occupying tenancy
  }) {
    return {
      id: overrides.id,
      name: `Room ${overrides.id}`,
      capacity: overrides.capacity,
      monthlyRate: '4500',
      house: { name: 'My House' },
      tenancies: overrides.tenancies.map((guests) => ({
        _count: { guests },
      })),
    };
  }

  it('no ACTIVE tenancy → empty list and the room table is never queried', async () => {
    const prisma = {
      tenancy: { findFirst: jest.fn().mockResolvedValue(null) },
      room: { findMany: jest.fn() },
    };
    const svc = await buildService(prisma, {});

    await expect(svc.vacancies(TENANT_ID)).resolves.toEqual([]);

    expect(prisma.tenancy.findFirst).toHaveBeenCalledWith(
      expect.objectContaining({
        where: { userId: TENANT_ID, status: 'ACTIVE' },
      }),
    );
    expect(prisma.room.findMany).not.toHaveBeenCalled();
  });

  it("platform-leak regression: the query is scoped to the caller's owner — another owner's rooms can never appear", async () => {
    const prisma = {
      tenancy: { findFirst: jest.fn().mockResolvedValue(myTenancy()) },
      room: { findMany: jest.fn().mockResolvedValue([]) },
    };
    const svc = await buildService(prisma, {});

    await svc.vacancies(TENANT_ID);

    // Ownership scoping is pushed into the Prisma where (repo convention):
    // rooms outside MY_OWNER's houses are excluded at the database, so no
    // other owner's houses, rates or slots can leak into the response.
    const arg = prisma.room.findMany.mock.calls[0][0] as {
      where: Record<string, unknown>;
    };
    expect(arg.where).toEqual({
      archivedAt: null,
      lockedAt: null,
      id: { not: MY_ROOM },
      house: { ownerId: MY_OWNER, lockedAt: null, archivedAt: null },
    });
  });

  it('excludes archived houses via the where clause (retired properties are never advertised)', async () => {
    const prisma = {
      tenancy: { findFirst: jest.fn().mockResolvedValue(myTenancy()) },
      room: { findMany: jest.fn().mockResolvedValue([]) },
    };
    const svc = await buildService(prisma, {});

    await svc.vacancies(TENANT_ID);

    const arg = prisma.room.findMany.mock.calls[0][0] as {
      where: { house: { archivedAt: unknown } };
    };
    expect(arg.where.house.archivedAt).toBeNull();
  });

  it('excludes locked ("parked") rooms and houses via the where clause', async () => {
    const prisma = {
      tenancy: { findFirst: jest.fn().mockResolvedValue(myTenancy()) },
      room: { findMany: jest.fn().mockResolvedValue([]) },
    };
    const svc = await buildService(prisma, {});

    await svc.vacancies(TENANT_ID);

    const arg = prisma.room.findMany.mock.calls[0][0] as {
      where: { lockedAt: unknown; house: { lockedAt: unknown } };
    };
    // Locked units are parked — tenancy creation on them is blocked by
    // assertRoomUnlocked, so advertising them would be a dead end.
    expect(arg.where.lockedAt).toBeNull();
    expect(arg.where.house.lockedAt).toBeNull();
  });

  it('returns only rooms with a free slot, shaped as availability + price', async () => {
    const prisma = {
      tenancy: { findFirst: jest.fn().mockResolvedValue(myTenancy()) },
      room: {
        findMany: jest
          .fn()
          .mockResolvedValue([
            vacancyRoom({ id: 'free', capacity: 2, tenancies: [0] }),
            vacancyRoom({ id: 'full', capacity: 1, tenancies: [0] }),
          ]),
      },
    };
    const svc = await buildService(prisma, {});

    const result = await svc.vacancies(TENANT_ID);

    expect(result).toEqual([
      {
        id: 'free',
        name: 'Room free',
        houseName: 'My House',
        capacity: 2,
        freeSlots: 1,
        monthlyRate: '4500',
      },
    ]);
  });

  it('counts active guests toward the free-slot math (read matches the write guard)', async () => {
    const prisma = {
      tenancy: { findFirst: jest.fn().mockResolvedValue(myTenancy()) },
      room: {
        findMany: jest.fn().mockResolvedValue([
          // capacity 3: 1 tenancy + 1 guest → 1 free slot, not 2
          vacancyRoom({ id: 'partly', capacity: 3, tenancies: [1] }),
          // capacity 2: 1 tenancy + 1 guest → full; create-tenancy would 409
          vacancyRoom({ id: 'guest-full', capacity: 2, tenancies: [1] }),
        ]),
      },
    };
    const svc = await buildService(prisma, {});

    const result = await svc.vacancies(TENANT_ID);

    expect(result).toEqual([
      expect.objectContaining({ id: 'partly', freeSlots: 1 }),
    ]);
  });
});

describe('RoomsService.listByHouse() / detail() occupancy', () => {
  it('listByHouse() counts tenancies + active guests as occupied', async () => {
    const prisma = {
      room: {
        findMany: jest.fn().mockResolvedValue([
          {
            id: ROOM_ID,
            name: 'A1',
            capacity: 4,
            // 2 tenancies, one hosting 1 guest → 3 occupants
            tenancies: [{ _count: { guests: 1 } }, { _count: { guests: 0 } }],
          },
        ]),
      },
    };
    const svc = await buildService(prisma, {});

    const [room] = await svc.listByHouse(OWNER_ID, HOUSE_ID);

    expect(room.occupied).toBe(3);
    expect(room).not.toHaveProperty('tenancies'); // raw rows are folded away
  });

  it('detail() counts guests in occupied and keeps the tenancy shape', async () => {
    const prisma = {
      room: {
        findFirst: jest.fn().mockResolvedValue({
          id: ROOM_ID,
          name: 'A1',
          capacity: 4,
          house: { id: HOUSE_ID, name: 'H' },
          items: [],
          tenancies: [
            {
              id: 'ten-1',
              user: null,
              invites: [],
              _count: { guests: 2 },
            },
          ],
        }),
      },
    };
    const svc = await buildService(prisma, {});

    const room = await svc.detail(OWNER_ID, ROOM_ID);

    expect(room.occupied).toBe(3); // 1 tenancy + 2 active guests
    expect(room.tenancies[0]).toMatchObject({ id: 'ten-1', activeInvite: null });
    expect(room.tenancies[0]).not.toHaveProperty('_count');
  });
});

describe('RoomsService.update() capacity floor', () => {
  function capacityPrisma(opts: { tenancies: number; guests: number }) {
    return {
      room: {
        findFirst: jest.fn().mockResolvedValue(buildRoom(null)),
        update: jest.fn().mockResolvedValue(buildRoom(null)),
      },
      tenancy: { count: jest.fn().mockResolvedValue(opts.tenancies) },
      guest: { count: jest.fn().mockResolvedValue(opts.guests) },
    };
  }
  const subscription = {
    assertRoomUnlocked: jest.fn().mockResolvedValue(undefined),
  };

  it('409s when lowering capacity below tenancies + active guests', async () => {
    const prisma = capacityPrisma({ tenancies: 2, guests: 1 }); // 3 occupants
    const svc = await buildService(prisma, subscription);

    await expect(
      svc.update(OWNER_ID, ROOM_ID, { capacity: 2 }),
    ).rejects.toThrow(/current 3 occupant/);
    expect(prisma.room.update).not.toHaveBeenCalled();
  });

  it('allows capacity equal to the current occupant count', async () => {
    const prisma = capacityPrisma({ tenancies: 1, guests: 1 }); // 2 occupants
    const svc = await buildService(prisma, subscription);

    await svc.update(OWNER_ID, ROOM_ID, { capacity: 2 });

    expect(prisma.room.update).toHaveBeenCalled();
  });

  it('skips the occupant count entirely when capacity is not being changed', async () => {
    const prisma = capacityPrisma({ tenancies: 0, guests: 0 });
    const svc = await buildService(prisma, subscription);

    await svc.update(OWNER_ID, ROOM_ID, { name: 'Renamed' });

    expect(prisma.tenancy.count).not.toHaveBeenCalled();
    expect(prisma.guest.count).not.toHaveBeenCalled();
    expect(prisma.room.update).toHaveBeenCalled();
  });
});

describe('RoomsService.create() archived-house guard', () => {
  it('409s when the parent house is archived, before any cap/lock check', async () => {
    const prisma = { room: { create: jest.fn() } };
    const houses = {
      assertOwned: jest
        .fn()
        .mockResolvedValue({ id: HOUSE_ID, archivedAt: new Date() }),
    };
    const subscription = { assertHouseUnlocked: jest.fn() };
    const module: TestingModule = await Test.createTestingModule({
      providers: [
        RoomsService,
        { provide: PrismaService, useValue: prisma },
        { provide: HousesService, useValue: houses },
        { provide: SubscriptionService, useValue: subscription },
      ],
    }).compile();
    const svc = module.get<RoomsService>(RoomsService);

    await expect(
      svc.create(OWNER_ID, HOUSE_ID, {
        name: 'R1',
        capacity: 1,
        monthlyRate: 4500,
      }),
    ).rejects.toThrow('Cannot add a room to an archived house');
    expect(subscription.assertHouseUnlocked).not.toHaveBeenCalled();
    expect(prisma.room.create).not.toHaveBeenCalled();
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

describe('RoomsService.create()', () => {
  function buildCreatePrisma(createImpl: jest.Mock) {
    return { room: { create: createImpl } };
  }
  function buildHousesUnarchived() {
    return {
      assertOwned: jest.fn().mockResolvedValue({ id: HOUSE_ID, archivedAt: null }),
    };
  }
  async function buildCreateService(
    prisma: object,
    houses: object,
    subscription: object,
  ): Promise<RoomsService> {
    const module: TestingModule = await Test.createTestingModule({
      providers: [
        RoomsService,
        { provide: PrismaService, useValue: prisma },
        { provide: HousesService, useValue: houses },
        { provide: SubscriptionService, useValue: subscription },
      ],
    }).compile();
    return module.get<RoomsService>(RoomsService);
  }

  it('happy path: checks unlocked + capacity before creating, converts monthlyRate to Decimal', async () => {
    const created = buildRoom(null);
    const create = jest.fn().mockResolvedValue(created);
    const prisma = buildCreatePrisma(create);
    const houses = buildHousesUnarchived();
    const subscription = {
      assertHouseUnlocked: jest.fn().mockResolvedValue(undefined),
      assertCanAddRoom: jest.fn().mockResolvedValue(undefined),
    };
    const svc = await buildCreateService(prisma, houses, subscription);

    const result = await svc.create(OWNER_ID, HOUSE_ID, {
      name: 'R1',
      capacity: 2,
      monthlyRate: 4500,
    });

    expect(subscription.assertHouseUnlocked).toHaveBeenCalledWith(HOUSE_ID);
    expect(subscription.assertCanAddRoom).toHaveBeenCalledWith(
      OWNER_ID,
      HOUSE_ID,
    );
    expect(create).toHaveBeenCalledWith({
      data: {
        houseId: HOUSE_ID,
        name: 'R1',
        capacity: 2,
        monthlyRate: expect.any(Prisma.Decimal),
        notes: undefined,
      },
    });
    const arg = create.mock.calls[0][0] as {
      data: { monthlyRate: Prisma.Decimal };
    };
    expect(arg.data.monthlyRate.toString()).toBe('4500');
    expect(result).toBe(created);
  });

  it('P2002 from room.create → ConflictException (duplicate room name in house)', async () => {
    const create = jest.fn().mockRejectedValue(p2002());
    const prisma = buildCreatePrisma(create);
    const houses = buildHousesUnarchived();
    const subscription = {
      assertHouseUnlocked: jest.fn().mockResolvedValue(undefined),
      assertCanAddRoom: jest.fn().mockResolvedValue(undefined),
    };
    const svc = await buildCreateService(prisma, houses, subscription);

    await expect(
      svc.create(OWNER_ID, HOUSE_ID, {
        name: 'R1',
        capacity: 2,
        monthlyRate: 4500,
      }),
    ).rejects.toThrow(
      new ConflictException(
        'A room with this name already exists in this house',
      ),
    );
  });

  it('a non-P2002 error from room.create propagates unchanged', async () => {
    const create = jest.fn().mockRejectedValue(new Error('connection lost'));
    const prisma = buildCreatePrisma(create);
    const houses = buildHousesUnarchived();
    const subscription = {
      assertHouseUnlocked: jest.fn().mockResolvedValue(undefined),
      assertCanAddRoom: jest.fn().mockResolvedValue(undefined),
    };
    const svc = await buildCreateService(prisma, houses, subscription);

    await expect(
      svc.create(OWNER_ID, HOUSE_ID, {
        name: 'R1',
        capacity: 2,
        monthlyRate: 4500,
      }),
    ).rejects.toThrow('connection lost');
  });
});

describe('RoomsService.update() duplicate-name conflict', () => {
  const subscription = {
    assertRoomUnlocked: jest.fn().mockResolvedValue(undefined),
  };

  it('P2002 from room.update → ConflictException', async () => {
    const prisma = {
      room: {
        findFirst: jest.fn().mockResolvedValue(buildRoom(null)),
        update: jest.fn().mockRejectedValue(p2002()),
      },
    };
    const svc = await buildService(prisma, subscription);
    await expect(
      svc.update(OWNER_ID, ROOM_ID, { name: 'Dup' }),
    ).rejects.toThrow(
      new ConflictException(
        'A room with this name already exists in this house',
      ),
    );
  });

  it('a non-P2002 error from room.update propagates unchanged', async () => {
    const prisma = {
      room: {
        findFirst: jest.fn().mockResolvedValue(buildRoom(null)),
        update: jest.fn().mockRejectedValue(new Error('connection lost')),
      },
    };
    const svc = await buildService(prisma, subscription);
    await expect(
      svc.update(OWNER_ID, ROOM_ID, { name: 'Dup' }),
    ).rejects.toThrow('connection lost');
  });
});

describe('RoomsService.archive()', () => {
  it('409s when occupants > 0: "Move out all tenants before archiving this room"', async () => {
    const prisma = {
      room: {
        findFirst: jest.fn().mockResolvedValue(buildRoom(null)),
        update: jest.fn(),
      },
      tenancy: { count: jest.fn().mockResolvedValue(2) },
    };
    const svc = await buildService(prisma, {});
    await expect(svc.archive(OWNER_ID, ROOM_ID)).rejects.toThrow(
      'Move out all tenants before archiving this room',
    );
    expect(prisma.room.update).not.toHaveBeenCalled();
  });

  it('occupants === 0 → succeeds, sets archivedAt to a Date', async () => {
    const archived = buildRoom(null, new Date());
    const prisma = {
      room: {
        findFirst: jest.fn().mockResolvedValue(buildRoom(null)),
        update: jest.fn().mockResolvedValue(archived),
      },
      tenancy: { count: jest.fn().mockResolvedValue(0) },
    };
    const svc = await buildService(prisma, {});
    const result = await svc.archive(OWNER_ID, ROOM_ID);
    expect(prisma.room.update).toHaveBeenCalledWith({
      where: { id: ROOM_ID },
      data: { archivedAt: expect.any(Date) as Date },
    });
    expect(result).toBe(archived);
  });
});

describe('RoomsService item methods', () => {
  const ITEM_ID = 'item-uuid';

  it('addItem() delegates to roomItem.create scoped to the owned room', async () => {
    const created = { id: ITEM_ID, roomId: ROOM_ID, name: 'Bed frame', quantity: 1 };
    const prisma = {
      room: { findFirst: jest.fn().mockResolvedValue(buildRoom(null)) },
      roomItem: { create: jest.fn().mockResolvedValue(created) },
    };
    const svc = await buildService(prisma, {});
    const result = await svc.addItem(OWNER_ID, ROOM_ID, {
      name: 'Bed frame',
      quantity: 1,
    });
    expect(prisma.roomItem.create).toHaveBeenCalledWith({
      data: { roomId: ROOM_ID, name: 'Bed frame', quantity: 1 },
    });
    expect(result).toBe(created);
  });

  it('addItem() 404s when the room is not owned', async () => {
    const prisma = {
      room: { findFirst: jest.fn().mockResolvedValue(null) },
      roomItem: { create: jest.fn() },
    };
    const svc = await buildService(prisma, {});
    await expect(
      svc.addItem(OWNER_ID, ROOM_ID, { name: 'Bed frame', quantity: 1 }),
    ).rejects.toThrow(NotFoundException);
    expect(prisma.roomItem.create).not.toHaveBeenCalled();
  });

  it('updateItem() delegates to roomItem.update after assertItemOwned', async () => {
    const updated = { id: ITEM_ID, name: 'New name' };
    const prisma = {
      roomItem: {
        findFirst: jest.fn().mockResolvedValue({ id: ITEM_ID }),
        update: jest.fn().mockResolvedValue(updated),
      },
    };
    const svc = await buildService(prisma, {});
    const result = await svc.updateItem(OWNER_ID, ITEM_ID, {
      name: 'New name',
    });
    expect(prisma.roomItem.update).toHaveBeenCalledWith({
      where: { id: ITEM_ID },
      data: { name: 'New name' },
    });
    expect(result).toBe(updated);
  });

  it('removeItem() delegates to roomItem.delete after assertItemOwned', async () => {
    const prisma = {
      roomItem: {
        findFirst: jest.fn().mockResolvedValue({ id: ITEM_ID }),
        delete: jest.fn().mockResolvedValue({ id: ITEM_ID }),
      },
    };
    const svc = await buildService(prisma, {});
    await svc.removeItem(OWNER_ID, ITEM_ID);
    expect(prisma.roomItem.delete).toHaveBeenCalledWith({
      where: { id: ITEM_ID },
    });
  });

  it('assertItemOwned throws NotFoundException when roomItem.findFirst resolves null (via updateItem)', async () => {
    const prisma = {
      roomItem: {
        findFirst: jest.fn().mockResolvedValue(null),
        update: jest.fn(),
      },
    };
    const svc = await buildService(prisma, {});
    await expect(
      svc.updateItem(OWNER_ID, ITEM_ID, { name: 'New name' }),
    ).rejects.toThrow(NotFoundException);
    expect(prisma.roomItem.update).not.toHaveBeenCalled();
  });

  it('assertItemOwned throws NotFoundException when roomItem.findFirst resolves null (via removeItem)', async () => {
    const prisma = {
      roomItem: {
        findFirst: jest.fn().mockResolvedValue(null),
        delete: jest.fn(),
      },
    };
    const svc = await buildService(prisma, {});
    await expect(svc.removeItem(OWNER_ID, ITEM_ID)).rejects.toThrow(
      NotFoundException,
    );
    expect(prisma.roomItem.delete).not.toHaveBeenCalled();
  });
});
