import { ForbiddenException, Injectable } from '@nestjs/common';
import { Tier } from '@prisma/client';
import { PrismaService } from '../prisma/prisma.service';
import { canAddWithinCap, tierCaps } from './tier-config';

@Injectable()
export class SubscriptionService {
  constructor(private readonly prisma: PrismaService) {}

  private async ownerTier(ownerId: string): Promise<Tier> {
    const owner = await this.prisma.user.findUniqueOrThrow({
      where: { id: ownerId },
      select: { tier: true },
    });
    return owner.tier;
  }

  async assertCanAddHouse(ownerId: string): Promise<void> {
    const tier = await this.ownerTier(ownerId);

    const count = await this.prisma.boardingHouse.count({
      where: { ownerId, lockedAt: null },
    });

    const { houseCap } = tierCaps(tier);

    if (!canAddWithinCap(count, houseCap)) {
      const cap = houseCap as number;
      throw new ForbiddenException(
        `Your ${tier} plan allows up to ${cap} active boarding ${cap === 1 ? 'house' : 'houses'}. Upgrade your plan or lock another to add more.`,
      );
    }
  }

  async assertCanAddRoom(ownerId: string, houseId: string): Promise<void> {
    const tier = await this.ownerTier(ownerId);

    const count = await this.prisma.room.count({
      where: { houseId, archivedAt: null, lockedAt: null },
    });

    const { roomCap } = tierCaps(tier);

    if (!canAddWithinCap(count, roomCap)) {
      const cap = roomCap as number;
      throw new ForbiddenException(
        `Your ${tier} plan allows up to ${cap} active ${cap === 1 ? 'room' : 'rooms'} per house. Upgrade your plan or lock another to add more.`,
      );
    }
  }

  /**
   * Owner-write guard: blocks management changes on a locked house.
   * Reads (and the money pipeline) are exempt — callers only invoke this
   * on owner-mutation paths (add/edit room, tenant, charge).
   */
  async assertHouseUnlocked(houseId: string): Promise<void> {
    const house = await this.prisma.boardingHouse.findUnique({
      where: { id: houseId },
      select: { lockedAt: true },
    });
    if (house?.lockedAt != null) {
      throw new ForbiddenException(
        "This boarding house is locked because it's over your plan's active limit. Unlock it or upgrade your plan to make changes.",
      );
    }
  }

  /**
   * Owner-write guard: blocks management changes on a locked room, and on
   * any room whose parent house is locked (a locked house freezes its rooms).
   */
  async assertRoomUnlocked(roomId: string): Promise<void> {
    const room = await this.prisma.room.findUnique({
      where: { id: roomId },
      select: { lockedAt: true, house: { select: { lockedAt: true } } },
    });
    if (room?.lockedAt != null) {
      throw new ForbiddenException(
        "This room is locked because it's over your plan's active limit. Unlock it or upgrade your plan to make changes.",
      );
    }
    if (room?.house?.lockedAt != null) {
      throw new ForbiddenException(
        "This room's boarding house is locked. Unlock the house or upgrade your plan to make changes.",
      );
    }
  }
}
