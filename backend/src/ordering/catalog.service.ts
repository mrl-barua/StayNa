import {
  BadRequestException,
  ForbiddenException,
  Injectable,
  NotFoundException,
} from '@nestjs/common';
import { Prisma, Tier } from '@prisma/client';
import type { AuthUser } from '../common/decorators/current-user.decorator';
import {
  CursorPageQueryDto,
  clampPageSize,
  toCursorPage,
} from '../common/pagination';
import { PrismaService } from '../prisma/prisma.service';
import { SubscriptionService } from '../subscription/subscription.service';

@Injectable()
export class CatalogService {
  constructor(
    private readonly prisma: PrismaService,
    private readonly subscription: SubscriptionService,
  ) {}

  /** Throws ForbiddenException unless the owner is on PRO. */
  async assertOwnerPro(ownerId: string): Promise<void> {
    const tier: Tier = await this.subscription.ownerTier(ownerId);
    if (tier !== Tier.PRO) {
      throw new ForbiddenException(
        'Ordering is a Pro feature. Upgrade to Pro to enable it.',
      );
    }
  }

  async setHouseOrdering(
    ownerId: string,
    houseId: string,
    enabled: boolean,
  ): Promise<{ orderingEnabled: boolean }> {
    if (enabled) await this.assertOwnerPro(ownerId);
    const { count } = await this.prisma.boardingHouse.updateMany({
      where: { id: houseId, ownerId },
      data: { orderingEnabled: enabled },
    });
    if (count === 0) throw new NotFoundException('House not found');
    return { orderingEnabled: enabled };
  }

  async createItem(
    ownerId: string,
    houseId: string,
    dto: {
      name: string;
      price: string;
      category?: string;
      stockCount?: number;
    },
  ) {
    await this.assertOwnerPro(ownerId);
    await this.assertHouseOwned(ownerId, houseId);
    const decimalPrice = new Prisma.Decimal(dto.price);
    if (decimalPrice.lte(0)) {
      throw new BadRequestException('Price must be greater than zero.');
    }
    return this.prisma.catalogItem.create({
      data: {
        houseId,
        name: dto.name,
        price: decimalPrice,
        category: dto.category,
        // Omitted (undefined) = untracked/unlimited stock.
        stockCount: dto.stockCount,
      },
    });
  }

  async updateItem(
    ownerId: string,
    itemId: string,
    dto: {
      name?: string;
      price?: string;
      category?: string;
      available?: boolean;
      stockCount?: number | null;
    },
  ) {
    await this.assertItemOwned(ownerId, itemId);
    let decimalPrice: Prisma.Decimal | undefined;
    if (dto.price !== undefined) {
      decimalPrice = new Prisma.Decimal(dto.price);
      if (decimalPrice.lte(0)) {
        throw new BadRequestException('Price must be greater than zero.');
      }
    }
    return this.prisma.catalogItem.update({
      where: { id: itemId },
      data: {
        name: dto.name,
        price: decimalPrice,
        category: dto.category,
        available: dto.available,
        // Omitted = unchanged; explicit null clears tracking back to unlimited.
        stockCount: dto.stockCount,
      },
    });
  }

  async archiveItem(ownerId: string, itemId: string): Promise<{ id: string }> {
    await this.assertItemOwned(ownerId, itemId);
    await this.prisma.catalogItem.update({
      where: { id: itemId },
      data: { archivedAt: new Date(), available: false },
    });
    return { id: itemId };
  }

  /**
   * Owner: the house's live catalog, oldest first (stable menu order) and
   * cursor-paginated (the payments envelope: `{ items, nextCursor }`). The
   * `id asc` tiebreak keeps the cursor stable when timestamps tie.
   */
  async listForHouse(
    ownerId: string,
    houseId: string,
    query: CursorPageQueryDto = {},
  ) {
    await this.assertHouseOwned(ownerId, houseId);
    const limit = clampPageSize(query.limit);
    const rows = await this.prisma.catalogItem.findMany({
      where: { houseId, archivedAt: null },
      orderBy: [{ createdAt: 'asc' }, { id: 'asc' }],
      // Over-fetch one row to detect whether a further page exists.
      take: limit + 1,
      ...(query.cursor ? { cursor: { id: query.cursor }, skip: 1 } : {}),
    });
    return toCursorPage(rows, limit);
  }

  async listAvailableForTenancy(
    user: AuthUser,
    tenancyId: string,
    query: CursorPageQueryDto = {},
  ) {
    // Only tenants reach this endpoint (controller enforces Role.TENANT).
    // Admin ordering API access is deferred to a later phase along with
    // admin-web ordering (out of scope v1); admins support via admin-web.
    const tenancy = await this.prisma.tenancy.findFirst({
      where: { id: tenancyId, userId: user.id },
      select: {
        room: {
          select: {
            house: {
              select: { id: true, ownerId: true, orderingEnabled: true },
            },
          },
        },
      },
    });
    if (!tenancy) throw new NotFoundException('Tenancy not found');
    const house = tenancy.room.house;
    await this.assertOwnerPro(house.ownerId);
    if (!house.orderingEnabled) {
      throw new ForbiddenException('Ordering is not enabled for this house.');
    }
    const limit = clampPageSize(query.limit);
    const rows = await this.prisma.catalogItem.findMany({
      where: { houseId: house.id, archivedAt: null, available: true },
      orderBy: [{ createdAt: 'asc' }, { id: 'asc' }],
      take: limit + 1,
      ...(query.cursor ? { cursor: { id: query.cursor }, skip: 1 } : {}),
    });
    return toCursorPage(rows, limit);
  }

  private async assertHouseOwned(ownerId: string, houseId: string) {
    const house = await this.prisma.boardingHouse.findFirst({
      where: { id: houseId, ownerId },
      select: { id: true },
    });
    if (!house) throw new NotFoundException('House not found');
  }

  private async assertItemOwned(ownerId: string, itemId: string) {
    const item = await this.prisma.catalogItem.findFirst({
      where: { id: itemId, archivedAt: null, house: { ownerId } },
      select: { id: true },
    });
    if (!item) throw new NotFoundException('Catalog item not found');
  }
}
