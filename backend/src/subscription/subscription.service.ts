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
}
