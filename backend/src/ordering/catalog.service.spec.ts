// catalog.service.spec.ts
import {
  BadRequestException,
  ForbiddenException,
  NotFoundException,
} from '@nestjs/common';
import { Prisma, Role, Tier } from '@prisma/client';
import { PrismaService } from '../prisma/prisma.service';
import { SubscriptionService } from '../subscription/subscription.service';
import { CatalogService } from './catalog.service';

const D = (v: number) => new Prisma.Decimal(v);

function build(prisma: object, tier: Tier = Tier.PRO): CatalogService {
  return new CatalogService(
    prisma as PrismaService,
    {
      ownerTier: jest.fn().mockResolvedValue(tier),
    } as unknown as SubscriptionService,
  );
}

describe('CatalogService.setHouseOrdering', () => {
  it('enables ordering for an owned house when the owner is PRO', async () => {
    const updateMany = jest.fn().mockResolvedValue({ count: 1 });
    const svc = build({ boardingHouse: { updateMany } }, Tier.PRO);

    const res = await svc.setHouseOrdering('owner-1', 'house-1', true);

    expect(res).toEqual({ orderingEnabled: true });
    expect(updateMany).toHaveBeenCalledWith({
      where: { id: 'house-1', ownerId: 'owner-1' },
      data: { orderingEnabled: true },
    });
  });

  it('blocks enabling when the owner is not PRO', async () => {
    const svc = build(
      { boardingHouse: { updateMany: jest.fn() } },
      Tier.STANDARD,
    );
    await expect(
      svc.setHouseOrdering('owner-1', 'house-1', true),
    ).rejects.toThrow(ForbiddenException);
  });

  it('404s when the house is not owned (updateMany affects 0 rows)', async () => {
    const updateMany = jest.fn().mockResolvedValue({ count: 0 });
    const svc = build({ boardingHouse: { updateMany } }, Tier.PRO);
    await expect(svc.setHouseOrdering('owner-1', 'nope', true)).rejects.toThrow(
      NotFoundException,
    );
  });

  it('disabling ordering does NOT require PRO gate', async () => {
    const updateMany = jest.fn().mockResolvedValue({ count: 1 });
    const svc = build({ boardingHouse: { updateMany } }, Tier.STANDARD);

    const res = await svc.setHouseOrdering('owner-1', 'house-1', false);
    expect(res).toEqual({ orderingEnabled: false });
  });
});

describe('CatalogService.createItem', () => {
  it('creates an item with a Decimal price for an owned house when PRO', async () => {
    const create = jest.fn().mockResolvedValue({ id: 'item-1' });
    const findFirst = jest.fn().mockResolvedValue({ id: 'house-1' });
    const svc = build(
      { boardingHouse: { findFirst }, catalogItem: { create } },
      Tier.PRO,
    );

    await svc.createItem('owner-1', 'house-1', {
      name: 'Water 5gal',
      price: '50.00',
    });

    expect(create).toHaveBeenCalledWith({
      data: {
        houseId: 'house-1',
        name: 'Water 5gal',
        price: D(50),
        category: undefined,
      },
    });
  });

  it('blocks createItem when not PRO', async () => {
    const svc = build(
      {
        boardingHouse: { findFirst: jest.fn() },
        catalogItem: { create: jest.fn() },
      },
      Tier.STANDARD,
    );
    await expect(
      svc.createItem('owner-1', 'house-1', { name: 'X', price: '1' }),
    ).rejects.toThrow(ForbiddenException);
  });

  it('404s when the house is not owned', async () => {
    const findFirst = jest.fn().mockResolvedValue(null);
    const svc = build(
      { boardingHouse: { findFirst }, catalogItem: { create: jest.fn() } },
      Tier.PRO,
    );
    await expect(
      svc.createItem('owner-1', 'no-house', { name: 'X', price: '1' }),
    ).rejects.toThrow(NotFoundException);
  });

  it('throws BadRequestException when price is "0" (zero not allowed)', async () => {
    const findFirst = jest.fn().mockResolvedValue({ id: 'house-1' });
    const svc = build(
      { boardingHouse: { findFirst }, catalogItem: { create: jest.fn() } },
      Tier.PRO,
    );
    await expect(
      svc.createItem('owner-1', 'house-1', { name: 'X', price: '0' }),
    ).rejects.toThrow(BadRequestException);
  });
});

describe('CatalogService.updateItem', () => {
  it('updates a catalog item belonging to the owner', async () => {
    const findFirst = jest.fn().mockResolvedValue({ id: 'item-1' });
    const update = jest.fn().mockResolvedValue({
      id: 'item-1',
      name: 'Updated',
      price: D(75),
      available: true,
    });
    const svc = build({ catalogItem: { findFirst, update } }, Tier.PRO);

    await svc.updateItem('owner-1', 'item-1', {
      name: 'Updated',
      price: '75.00',
    });

    expect(update).toHaveBeenCalledWith({
      where: { id: 'item-1' },
      data: {
        name: 'Updated',
        price: D(75),
        category: undefined,
        available: undefined,
      },
    });
  });

  it('404s when the item is not owned by the caller', async () => {
    const findFirst = jest.fn().mockResolvedValue(null);
    const svc = build(
      { catalogItem: { findFirst, update: jest.fn() } },
      Tier.PRO,
    );
    await expect(svc.updateItem('owner-1', 'foreign-item', {})).rejects.toThrow(
      NotFoundException,
    );
  });

  it('404s when the item is already archived (soft-delete is permanent)', async () => {
    const findFirst = jest.fn().mockResolvedValue(null);
    const svc = build(
      { catalogItem: { findFirst, update: jest.fn() } },
      Tier.PRO,
    );
    await expect(
      svc.updateItem('owner-1', 'archived-item-id', { available: true }),
    ).rejects.toThrow(NotFoundException);
  });

  it('throws BadRequestException when price is "0" (zero not allowed)', async () => {
    const findFirst = jest.fn().mockResolvedValue({ id: 'item-1' });
    const svc = build(
      { catalogItem: { findFirst, update: jest.fn() } },
      Tier.PRO,
    );
    await expect(
      svc.updateItem('owner-1', 'item-1', { price: '0' }),
    ).rejects.toThrow(BadRequestException);
  });
});

describe('CatalogService.archiveItem', () => {
  it('soft-deletes (sets archivedAt + available=false) an owned item', async () => {
    const findFirst = jest.fn().mockResolvedValue({ id: 'item-1' });
    const update = jest.fn().mockResolvedValue({ id: 'item-1' });
    const svc = build({ catalogItem: { findFirst, update } }, Tier.PRO);

    await svc.archiveItem('owner-1', 'item-1');

    expect(update.mock.calls[0][0].data.archivedAt).toBeInstanceOf(Date);
    expect(update.mock.calls[0][0].data.available).toBe(false);
  });

  it('returns { id } after archiving', async () => {
    const findFirst = jest.fn().mockResolvedValue({ id: 'item-1' });
    const update = jest.fn().mockResolvedValue({ id: 'item-1' });
    const svc = build({ catalogItem: { findFirst, update } }, Tier.PRO);

    const res = await svc.archiveItem('owner-1', 'item-1');
    expect(res).toEqual({ id: 'item-1' });
  });
});

// The first `findMany` argument, typed so assertions on take/cursor/orderBy
// stay safe (the bare mock-call tuple is `any`).
const catalogFindManyArg = (
  findMany: jest.Mock,
): Prisma.CatalogItemFindManyArgs => {
  const calls = findMany.mock.calls as Prisma.CatalogItemFindManyArgs[][];
  return calls[0][0];
};

describe('CatalogService.listForHouse', () => {
  it('lists non-archived items for an owned house, cursor-paginated', async () => {
    const findFirst = jest.fn().mockResolvedValue({ id: 'house-1' });
    const findMany = jest.fn().mockResolvedValue([{ id: 'item-1' }]);
    const svc = build(
      { boardingHouse: { findFirst }, catalogItem: { findMany } },
      Tier.PRO,
    );

    const result = await svc.listForHouse('owner-1', 'house-1');

    expect(findMany).toHaveBeenCalledWith({
      where: { houseId: 'house-1', archivedAt: null },
      orderBy: [{ createdAt: 'asc' }, { id: 'asc' }],
      take: 21, // limit (20) + 1 sentinel
    });
    expect(result.items).toEqual([{ id: 'item-1' }]);
    expect(result.nextCursor).toBeNull(); // one row < page size → last page
  });

  it('honors limit + cursor and returns nextCursor when more rows exist', async () => {
    const findFirst = jest.fn().mockResolvedValue({ id: 'house-1' });
    // limit 2 → take 3; three rows back means a third page item exists.
    const findMany = jest
      .fn()
      .mockResolvedValue([{ id: 'a' }, { id: 'b' }, { id: 'c' }]);
    const svc = build(
      { boardingHouse: { findFirst }, catalogItem: { findMany } },
      Tier.PRO,
    );

    const result = await svc.listForHouse('owner-1', 'house-1', {
      limit: 2,
      cursor: 'z',
    });

    const arg = catalogFindManyArg(findMany);
    expect(arg.take).toBe(3);
    expect(arg.cursor).toEqual({ id: 'z' });
    expect(arg.skip).toBe(1); // skip the cursor row itself
    expect(result.items.map((i) => i.id)).toEqual(['a', 'b']);
    expect(result.nextCursor).toBe('b'); // last returned id, not the sentinel
  });

  it('404s when the house is not owned', async () => {
    const findFirst = jest.fn().mockResolvedValue(null);
    const svc = build(
      { boardingHouse: { findFirst }, catalogItem: { findMany: jest.fn() } },
      Tier.PRO,
    );
    await expect(svc.listForHouse('owner-1', 'no-house')).rejects.toThrow(
      NotFoundException,
    );
  });
});

describe('CatalogService.listAvailableForTenancy', () => {
  const house = { id: 'house-1', ownerId: 'owner-1', orderingEnabled: true };
  const tenancy = { room: { house } };

  it('returns available+active items for a tenant when house ordering is enabled', async () => {
    const findFirst = jest.fn().mockResolvedValue(tenancy);
    const findMany = jest.fn().mockResolvedValue([{ id: 'item-1' }]);
    const svc = build(
      { tenancy: { findFirst }, catalogItem: { findMany } },
      Tier.PRO,
    );

    const user = { id: 'user-1', role: Role.TENANT };
    const result = await svc.listAvailableForTenancy(user, 'tenancy-1');

    // tenancy lookup always scopes to the caller's userId (admin API deferred to later phase)
    expect(findFirst).toHaveBeenCalledWith(
      expect.objectContaining({ where: { id: 'tenancy-1', userId: 'user-1' } }),
    );
    expect(findMany).toHaveBeenCalledWith({
      where: { houseId: 'house-1', archivedAt: null, available: true },
      orderBy: [{ createdAt: 'asc' }, { id: 'asc' }],
      take: 21, // limit (20) + 1 sentinel
    });
    expect(result.items).toEqual([{ id: 'item-1' }]);
    expect(result.nextCursor).toBeNull();
  });

  it('honors limit + cursor and returns nextCursor when more rows exist', async () => {
    const findFirst = jest.fn().mockResolvedValue(tenancy);
    const findMany = jest
      .fn()
      .mockResolvedValue([{ id: 'a' }, { id: 'b' }, { id: 'c' }]);
    const svc = build(
      { tenancy: { findFirst }, catalogItem: { findMany } },
      Tier.PRO,
    );

    const user = { id: 'user-1', role: Role.TENANT };
    const result = await svc.listAvailableForTenancy(user, 'tenancy-1', {
      limit: 2,
      cursor: 'z',
    });

    const arg = catalogFindManyArg(findMany);
    expect(arg.take).toBe(3);
    expect(arg.cursor).toEqual({ id: 'z' });
    expect(arg.skip).toBe(1);
    expect(result.items.map((i) => i.id)).toEqual(['a', 'b']);
    expect(result.nextCursor).toBe('b');
  });

  it('throws ForbiddenException when ordering is not enabled for the house', async () => {
    const findFirst = jest.fn().mockResolvedValue({
      room: { house: { ...house, orderingEnabled: false } },
    });
    const svc = build(
      { tenancy: { findFirst }, catalogItem: { findMany: jest.fn() } },
      Tier.PRO,
    );

    const user = { id: 'user-1', role: Role.TENANT };
    await expect(
      svc.listAvailableForTenancy(user, 'tenancy-1'),
    ).rejects.toThrow(ForbiddenException);
  });

  it('throws NotFoundException when tenancy is not found', async () => {
    const findFirst = jest.fn().mockResolvedValue(null);
    const svc = build({ tenancy: { findFirst } }, Tier.PRO);

    const user = { id: 'user-1', role: Role.TENANT };
    await expect(
      svc.listAvailableForTenancy(user, 'bad-tenancy'),
    ).rejects.toThrow(NotFoundException);
  });

  // Admin ordering API access is deferred to a later phase along with admin-web
  // ordering (out of scope v1). The admin-bypass test has been removed; admins
  // support via admin-web and the existing bills drill-down.
  it('throws ForbiddenException when owner is not PRO (even with valid tenancy)', async () => {
    const findFirst = jest.fn().mockResolvedValue(tenancy);
    const svc = build(
      { tenancy: { findFirst }, catalogItem: { findMany: jest.fn() } },
      Tier.STANDARD,
    );

    const user = { id: 'user-1', role: Role.TENANT };
    await expect(
      svc.listAvailableForTenancy(user, 'tenancy-1'),
    ).rejects.toThrow(ForbiddenException);
  });
});
