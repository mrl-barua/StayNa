import {
  BadRequestException,
  ConflictException,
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
import { withEffectivePrice } from './catalog-pricing';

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
      promoPrice?: string;
      promoStartsAt?: string;
      promoEndsAt?: string;
    },
  ) {
    await this.assertOwnerPro(ownerId);
    await this.assertHouseOwned(ownerId, houseId);
    const decimalPrice = new Prisma.Decimal(dto.price);
    if (decimalPrice.lte(0)) {
      throw new BadRequestException('Price must be greater than zero.');
    }
    let promoPrice: Prisma.Decimal | undefined;
    if (dto.promoPrice !== undefined) {
      promoPrice = new Prisma.Decimal(dto.promoPrice);
      if (promoPrice.lte(0)) {
        throw new BadRequestException('Promo price must be greater than zero.');
      }
      if (promoPrice.gte(decimalPrice)) {
        throw new ConflictException(
          'Promo price must be less than the regular price.',
        );
      }
    }
    const promoStartsAt = dto.promoStartsAt
      ? new Date(dto.promoStartsAt)
      : undefined;
    const promoEndsAt = dto.promoEndsAt ? new Date(dto.promoEndsAt) : undefined;
    this.assertPromoWindowOrder(promoStartsAt ?? null, promoEndsAt ?? null);
    const item = await this.prisma.catalogItem.create({
      data: {
        houseId,
        name: dto.name,
        price: decimalPrice,
        category: dto.category,
        // Omitted (undefined) = untracked/unlimited stock.
        stockCount: dto.stockCount,
        promoPrice,
        promoStartsAt,
        promoEndsAt,
      },
    });
    return withEffectivePrice(item);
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
      promoPrice?: string | null;
      promoStartsAt?: string | null;
      promoEndsAt?: string | null;
    },
  ) {
    const existing = await this.assertItemOwned(ownerId, itemId);
    let decimalPrice: Prisma.Decimal | undefined;
    if (dto.price !== undefined) {
      decimalPrice = new Prisma.Decimal(dto.price);
      if (decimalPrice.lte(0)) {
        throw new BadRequestException('Price must be greater than zero.');
      }
    }

    // Tri-state: undefined = unchanged, null = explicit clear, else = set.
    let promoPrice: Prisma.Decimal | null | undefined;
    if (dto.promoPrice === null) {
      promoPrice = null;
    } else if (dto.promoPrice !== undefined) {
      promoPrice = new Prisma.Decimal(dto.promoPrice);
      if (promoPrice.lte(0)) {
        throw new BadRequestException('Promo price must be greater than zero.');
      }
    }
    const effectivePriceFloor = decimalPrice ?? existing.price;
    const effectivePromoPrice =
      promoPrice !== undefined ? promoPrice : existing.promoPrice;
    if (effectivePromoPrice != null && effectivePromoPrice.gte(effectivePriceFloor)) {
      throw new ConflictException(
        'Promo price must be less than the regular price.',
      );
    }

    let promoStartsAt: Date | null | undefined;
    if (dto.promoStartsAt === null) {
      promoStartsAt = null;
    } else if (dto.promoStartsAt !== undefined) {
      promoStartsAt = new Date(dto.promoStartsAt);
    }
    let promoEndsAt: Date | null | undefined;
    if (dto.promoEndsAt === null) {
      promoEndsAt = null;
    } else if (dto.promoEndsAt !== undefined) {
      promoEndsAt = new Date(dto.promoEndsAt);
    }
    const effectiveStartsAt =
      promoStartsAt !== undefined ? promoStartsAt : existing.promoStartsAt;
    const effectiveEndsAt =
      promoEndsAt !== undefined ? promoEndsAt : existing.promoEndsAt;
    this.assertPromoWindowOrder(effectiveStartsAt, effectiveEndsAt);

    const item = await this.prisma.catalogItem.update({
      where: { id: itemId },
      data: {
        name: dto.name,
        price: decimalPrice,
        category: dto.category,
        available: dto.available,
        // Omitted = unchanged; explicit null clears tracking back to unlimited.
        stockCount: dto.stockCount,
        promoPrice,
        promoStartsAt,
        promoEndsAt,
      },
    });
    return withEffectivePrice(item);
  }

  /** Rejects a promo window whose end is not strictly after its start. */
  private assertPromoWindowOrder(
    startsAt: Date | null,
    endsAt: Date | null,
  ): void {
    if (startsAt && endsAt && endsAt <= startsAt) {
      throw new BadRequestException(
        'promoEndsAt must be after promoStartsAt.',
      );
    }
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
    const page = toCursorPage(rows, limit);
    return { ...page, items: page.items.map(withEffectivePrice) };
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
    const page = toCursorPage(rows, limit);
    return { ...page, items: page.items.map(withEffectivePrice) };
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
    });
    if (!item) throw new NotFoundException('Catalog item not found');
    return item;
  }
}
