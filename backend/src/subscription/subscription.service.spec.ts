import { ForbiddenException } from '@nestjs/common';
import { Test, TestingModule } from '@nestjs/testing';
import { Tier } from '@prisma/client';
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
