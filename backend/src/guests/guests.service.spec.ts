import {
  BadRequestException,
  ConflictException,
  ForbiddenException,
} from '@nestjs/common';
import { Test, TestingModule } from '@nestjs/testing';
import { Prisma, TenancyStatus } from '@prisma/client';
import { PrismaService } from '../prisma/prisma.service';
import { SubscriptionService } from '../subscription/subscription.service';
import { NotificationsService } from '../notifications/notifications.service';
import { UploadsService } from '../uploads/uploads.service';
import { GuestsService } from './guests.service';

const OWNER_ID = 'owner-uuid';
const ROOM_ID = 'room-uuid';
const TENANCY_ID = 'tenancy-uuid';
const GUEST_ID = 'guest-uuid';

async function buildService(
  prismaMock: object,
  subscriptionMock: object,
  uploadsMock: object,
): Promise<GuestsService> {
  const module: TestingModule = await Test.createTestingModule({
    providers: [
      GuestsService,
      { provide: PrismaService, useValue: prismaMock },
      { provide: SubscriptionService, useValue: subscriptionMock },
      { provide: UploadsService, useValue: uploadsMock },
      { provide: NotificationsService, useValue: { create: jest.fn() } },
    ],
  }).compile();
  return module.get<GuestsService>(GuestsService);
}

/** Tenancy lookup result for add(), with room fee/capacity knobs. */
function tenancyFindFirst(opts: {
  status?: TenancyStatus;
  capacity?: number;
  guestFee?: number | null;
  defaultGuestFee?: number | null;
}) {
  return {
    id: TENANCY_ID,
    status: opts.status ?? TenancyStatus.ACTIVE,
    roomId: ROOM_ID,
    room: {
      capacity: opts.capacity ?? 4,
      guestFee:
        opts.guestFee == null ? null : new Prisma.Decimal(opts.guestFee),
      house: {
        defaultGuestFee:
          opts.defaultGuestFee == null
            ? null
            : new Prisma.Decimal(opts.defaultGuestFee),
      },
    },
  };
}

/** Builds an add()-ready prisma mock with capacity counts and a capturing create. */
function addPrisma(opts: {
  tenancy: ReturnType<typeof tenancyFindFirst> | null;
  tenancyCount?: number;
  guestCount?: number;
}) {
  const guestCreate = jest
    .fn()
    .mockImplementation(({ data }: { data: unknown }) => ({
      id: GUEST_ID,
      ...(data as object),
    }));
  const tx = {
    tenancy: { count: jest.fn().mockResolvedValue(opts.tenancyCount ?? 0) },
    guest: {
      count: jest.fn().mockResolvedValue(opts.guestCount ?? 0),
      create: guestCreate,
    },
  };
  const prisma = {
    tenancy: { findFirst: jest.fn().mockResolvedValue(opts.tenancy) },
    $transaction: jest.fn((cb: (t: typeof tx) => unknown) => cb(tx)),
  };
  return { prisma, tx, guestCreate };
}

describe('GuestsService.add — fee resolution', () => {
  it('uses the explicit dto.feeAmount when provided', async () => {
    const { prisma, guestCreate } = addPrisma({
      tenancy: tenancyFindFirst({ guestFee: 200, defaultGuestFee: 100 }),
    });
    const subscription = { assertRoomUnlocked: jest.fn() };
    const uploads = { saveImage: jest.fn() };
    const svc = await buildService(prisma, subscription, uploads);

    await svc.add(OWNER_ID, TENANCY_ID, { name: 'Guest', feeAmount: 300 });

    const fee = guestCreate.mock.calls[0][0].data.feeAmount;
    expect(new Prisma.Decimal(fee).toNumber()).toBe(300);
  });

  it('falls back to room.guestFee when dto omits the fee', async () => {
    const { prisma, guestCreate } = addPrisma({
      tenancy: tenancyFindFirst({ guestFee: 200, defaultGuestFee: 100 }),
    });
    const subscription = { assertRoomUnlocked: jest.fn() };
    const uploads = { saveImage: jest.fn() };
    const svc = await buildService(prisma, subscription, uploads);

    await svc.add(OWNER_ID, TENANCY_ID, { name: 'Guest' });

    const fee = guestCreate.mock.calls[0][0].data.feeAmount;
    expect(new Prisma.Decimal(fee).toNumber()).toBe(200);
  });

  it('falls back to house.defaultGuestFee when room has none', async () => {
    const { prisma, guestCreate } = addPrisma({
      tenancy: tenancyFindFirst({ guestFee: null, defaultGuestFee: 100 }),
    });
    const subscription = { assertRoomUnlocked: jest.fn() };
    const uploads = { saveImage: jest.fn() };
    const svc = await buildService(prisma, subscription, uploads);

    await svc.add(OWNER_ID, TENANCY_ID, { name: 'Guest' });

    const fee = guestCreate.mock.calls[0][0].data.feeAmount;
    expect(new Prisma.Decimal(fee).toNumber()).toBe(100);
  });

  it('throws BadRequest when no fee is set anywhere', async () => {
    const { prisma, guestCreate } = addPrisma({
      tenancy: tenancyFindFirst({ guestFee: null, defaultGuestFee: null }),
    });
    const subscription = { assertRoomUnlocked: jest.fn() };
    const uploads = { saveImage: jest.fn() };
    const svc = await buildService(prisma, subscription, uploads);

    await expect(
      svc.add(OWNER_ID, TENANCY_ID, { name: 'Guest' }),
    ).rejects.toThrow(BadRequestException);
    expect(guestCreate).not.toHaveBeenCalled();
  });

  it('treats room.guestFee of 0 as a valid fee (not falsy fallthrough)', async () => {
    const { prisma, guestCreate } = addPrisma({
      tenancy: tenancyFindFirst({
        guestFee: 0,
        defaultGuestFee: 500,
      }),
    });
    const subscription = { assertRoomUnlocked: jest.fn() };
    const uploads = { saveImage: jest.fn() };
    const svc = await buildService(prisma, subscription, uploads);

    await svc.add(OWNER_ID, TENANCY_ID, { name: 'Guest' });

    const fee: Prisma.Decimal = guestCreate.mock.calls[0][0].data.feeAmount;
    expect(fee.equals(new Prisma.Decimal(0))).toBe(true);
  });
});

describe('GuestsService.add — guards & side-effects', () => {
  it('404s when the tenancy is not owned', async () => {
    const { prisma } = addPrisma({ tenancy: null });
    const subscription = { assertRoomUnlocked: jest.fn() };
    const uploads = { saveImage: jest.fn() };
    const svc = await buildService(prisma, subscription, uploads);

    await expect(
      svc.add(OWNER_ID, TENANCY_ID, { name: 'Guest', feeAmount: 100 }),
    ).rejects.toThrow('Tenancy not found');
    expect(subscription.assertRoomUnlocked).not.toHaveBeenCalled();
  });

  it('rejects an ARCHIVED tenancy with ConflictException', async () => {
    const { prisma } = addPrisma({
      tenancy: tenancyFindFirst({ status: TenancyStatus.ARCHIVED }),
    });
    const subscription = { assertRoomUnlocked: jest.fn() };
    const uploads = { saveImage: jest.fn() };
    const svc = await buildService(prisma, subscription, uploads);

    await expect(
      svc.add(OWNER_ID, TENANCY_ID, { name: 'Guest', feeAmount: 100 }),
    ).rejects.toThrow(ConflictException);
    expect(subscription.assertRoomUnlocked).not.toHaveBeenCalled();
  });

  it('propagates ForbiddenException when the room is locked', async () => {
    const { prisma } = addPrisma({
      tenancy: tenancyFindFirst({ defaultGuestFee: 100 }),
    });
    const subscription = {
      assertRoomUnlocked: jest
        .fn()
        .mockRejectedValue(new ForbiddenException('locked')),
    };
    const uploads = { saveImage: jest.fn() };
    const svc = await buildService(prisma, subscription, uploads);

    await expect(
      svc.add(OWNER_ID, TENANCY_ID, { name: 'Guest' }),
    ).rejects.toThrow(ForbiddenException);
  });

  it('throws "Room is full" when tenants + active guests >= capacity', async () => {
    const { prisma, guestCreate } = addPrisma({
      tenancy: tenancyFindFirst({ capacity: 3, defaultGuestFee: 100 }),
      tenancyCount: 2,
      guestCount: 1, // 2 + 1 == capacity 3
    });
    const subscription = { assertRoomUnlocked: jest.fn() };
    const uploads = { saveImage: jest.fn() };
    const svc = await buildService(prisma, subscription, uploads);

    await expect(
      svc.add(OWNER_ID, TENANCY_ID, { name: 'Guest' }),
    ).rejects.toThrow(/Room is full \(3\/3 slots taken\)/);
    expect(guestCreate).not.toHaveBeenCalled();
  });

  it('saves the photo to the "guests" subdir when provided', async () => {
    const { prisma, guestCreate } = addPrisma({
      tenancy: tenancyFindFirst({ defaultGuestFee: 100 }),
    });
    const subscription = { assertRoomUnlocked: jest.fn() };
    const uploads = {
      saveImage: jest.fn().mockResolvedValue('guests/photo.jpg'),
    };
    const svc = await buildService(prisma, subscription, uploads);

    const photo = { mimetype: 'image/jpeg' } as Express.Multer.File;
    await svc.add(OWNER_ID, TENANCY_ID, { name: 'Guest' }, photo);

    expect(uploads.saveImage).toHaveBeenCalledWith(photo, 'guests');
    expect(guestCreate.mock.calls[0][0].data.photoPath).toBe(
      'guests/photo.jpg',
    );
  });

  it('runs the capacity check + create in a SERIALIZABLE transaction', async () => {
    const { prisma } = addPrisma({
      tenancy: tenancyFindFirst({ defaultGuestFee: 100 }),
    });
    const svc = await buildService(
      prisma,
      { assertRoomUnlocked: jest.fn() },
      { saveImage: jest.fn() },
    );

    await svc.add(OWNER_ID, TENANCY_ID, { name: 'Guest' });

    expect(prisma.$transaction).toHaveBeenCalledWith(expect.any(Function), {
      isolationLevel: Prisma.TransactionIsolationLevel.Serializable,
    });
  });

  it('retries once on P2034, then surfaces a 409 if it loses again', async () => {
    const p2034 = new Prisma.PrismaClientKnownRequestError('write conflict', {
      code: 'P2034',
      clientVersion: 'test',
    });
    const prisma = {
      tenancy: {
        findFirst: jest
          .fn()
          .mockResolvedValue(tenancyFindFirst({ defaultGuestFee: 100 })),
      },
      $transaction: jest.fn().mockRejectedValue(p2034),
    };
    const svc = await buildService(
      prisma,
      { assertRoomUnlocked: jest.fn() },
      { saveImage: jest.fn() },
    );

    await expect(
      svc.add(OWNER_ID, TENANCY_ID, { name: 'Guest' }),
    ).rejects.toThrow(ConflictException);
    expect(prisma.$transaction).toHaveBeenCalledTimes(2); // initial + 1 retry
  });
});

describe('GuestsService.remove', () => {
  it('sets removedAt and does NOT call the lock guard', async () => {
    const update = jest.fn().mockResolvedValue({ id: GUEST_ID });
    const prisma = {
      guest: {
        findFirst: jest.fn().mockResolvedValue({
          id: GUEST_ID,
          removedAt: null,
          tenancy: { roomId: ROOM_ID },
        }),
        update,
      },
    };
    const subscription = { assertRoomUnlocked: jest.fn() };
    const svc = await buildService(prisma, subscription, {});

    await svc.remove(OWNER_ID, GUEST_ID);

    expect(update).toHaveBeenCalledWith({
      where: { id: GUEST_ID },
      data: { removedAt: expect.any(Date) },
    });
    expect(subscription.assertRoomUnlocked).not.toHaveBeenCalled();
  });

  it('is idempotent — already-removed guest is not updated again', async () => {
    const update = jest.fn();
    const prisma = {
      guest: {
        findFirst: jest.fn().mockResolvedValue({
          id: GUEST_ID,
          removedAt: new Date('2026-01-01'),
          tenancy: { roomId: ROOM_ID },
        }),
        update,
      },
    };
    const subscription = { assertRoomUnlocked: jest.fn() };
    const svc = await buildService(prisma, subscription, {});

    await svc.remove(OWNER_ID, GUEST_ID);

    expect(update).not.toHaveBeenCalled();
  });
});

describe('GuestsService.update', () => {
  it('is blocked when the room is locked', async () => {
    const prisma = {
      guest: {
        findFirst: jest.fn().mockResolvedValue({
          id: GUEST_ID,
          removedAt: null,
          tenancy: { roomId: ROOM_ID },
        }),
        update: jest.fn(),
      },
    };
    const subscription = {
      assertRoomUnlocked: jest
        .fn()
        .mockRejectedValue(new ForbiddenException('locked')),
    };
    const svc = await buildService(prisma, subscription, {});

    await expect(
      svc.update(OWNER_ID, GUEST_ID, { feeAmount: 250 }),
    ).rejects.toThrow(ForbiddenException);
    expect(subscription.assertRoomUnlocked).toHaveBeenCalledWith(ROOM_ID);
  });

  it('updates name and fee snapshot (Decimal)', async () => {
    const update = jest.fn().mockResolvedValue({ id: GUEST_ID });
    const prisma = {
      guest: {
        findFirst: jest.fn().mockResolvedValue({
          id: GUEST_ID,
          removedAt: null,
          tenancy: { roomId: ROOM_ID },
        }),
        update,
      },
    };
    const subscription = { assertRoomUnlocked: jest.fn() };
    const svc = await buildService(prisma, subscription, {});

    await svc.update(OWNER_ID, GUEST_ID, { name: 'Renamed', feeAmount: 250 });

    const data = update.mock.calls[0][0].data;
    expect(data.name).toBe('Renamed');
    expect(new Prisma.Decimal(data.feeAmount).toNumber()).toBe(250);
  });
});

describe('GuestsService.listForTenancy', () => {
  it('returns only active guests ordered by addedAt', async () => {
    const findMany = jest
      .fn()
      .mockResolvedValue([{ id: GUEST_ID, removedAt: null }]);
    const prisma = {
      tenancy: { findFirst: jest.fn().mockResolvedValue({ id: TENANCY_ID }) },
      guest: { findMany },
    };
    const svc = await buildService(prisma, {}, {});

    const result = await svc.listForTenancy(OWNER_ID, TENANCY_ID);

    expect(findMany).toHaveBeenCalledWith({
      where: { tenancyId: TENANCY_ID, removedAt: null },
      orderBy: { addedAt: 'asc' },
    });
    expect(result).toHaveLength(1);
  });
});
