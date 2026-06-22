import {
  ForbiddenException,
  Injectable,
  NotFoundException,
} from '@nestjs/common';
import { Prisma, Role, Tier } from '@prisma/client';
import type { AuthUser } from '../common/decorators/current-user.decorator';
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
    // ownerTier is a private method on SubscriptionService; we cast to access it
    // here so CatalogService can reuse the tier check without duplicating the DB query.
    const tier: Tier = await (
      this.subscription as unknown as { ownerTier(id: string): Promise<Tier> }
    ).ownerTier(ownerId);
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
    dto: { name: string; price: string; category?: string },
  ) {
    await this.assertOwnerPro(ownerId);
    await this.assertHouseOwned(ownerId, houseId);
    return this.prisma.catalogItem.create({
      data: {
        houseId,
        name: dto.name,
        price: new Prisma.Decimal(dto.price),
        category: dto.category,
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
    },
  ) {
    await this.assertItemOwned(ownerId, itemId);
    return this.prisma.catalogItem.update({
      where: { id: itemId },
      data: {
        name: dto.name,
        price: dto.price !== undefined ? new Prisma.Decimal(dto.price) : undefined,
        category: dto.category,
        available: dto.available,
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

  async listForHouse(ownerId: string, houseId: string) {
    await this.assertHouseOwned(ownerId, houseId);
    return this.prisma.catalogItem.findMany({
      where: { houseId, archivedAt: null },
      orderBy: { createdAt: 'asc' },
    });
  }

  async listAvailableForTenancy(user: AuthUser, tenancyId: string) {
    const tenancy = await this.prisma.tenancy.findFirst({
      where: {
        id: tenancyId,
        ...(user.role === Role.TENANT ? { userId: user.id } : {}),
      },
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
    if (user.role !== Role.ADMIN) await this.assertOwnerPro(house.ownerId);
    if (!house.orderingEnabled) {
      throw new ForbiddenException('Ordering is not enabled for this house.');
    }
    return this.prisma.catalogItem.findMany({
      where: { houseId: house.id, archivedAt: null, available: true },
      orderBy: { createdAt: 'asc' },
    });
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
      where: { id: itemId, house: { ownerId } },
      select: { id: true },
    });
    if (!item) throw new NotFoundException('Catalog item not found');
  }
}
