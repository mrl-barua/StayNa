import { ForbiddenException } from '@nestjs/common';
import { Test, TestingModule } from '@nestjs/testing';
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
