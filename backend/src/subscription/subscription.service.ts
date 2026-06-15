import { ForbiddenException, Injectable } from '@nestjs/common';
import { Tier } from '@prisma/client';
import { PrismaService } from '../prisma/prisma.service';
import { canAddWithinCap, tierCaps } from './tier-config';

@Injectable()
export class SubscriptionService {
  constructor(private readonly prisma: PrismaService) {}

  async assertCanAddHouse(ownerId: string): Promise<void> {
    const { tier } = await this.prisma.user.findUniqueOrThrow({
      where: { id: ownerId },
      select: { tier: true },
    });

    const count = await this.prisma.boardingHouse.count({
      where: { ownerId, lockedAt: null },
    });

    const { houseCap } = tierCaps(tier as Tier);

    if (!canAddWithinCap(count, houseCap)) {
      throw new ForbiddenException(
        `Your ${tier} plan allows up to ${houseCap} active boarding house(s). Upgrade your plan or lock another to add more.`,
      );
    }
  }

  async assertCanAddRoom(ownerId: string, houseId: string): Promise<void> {
    const { tier } = await this.prisma.user.findUniqueOrThrow({
      where: { id: ownerId },
      select: { tier: true },
    });

    const count = await this.prisma.room.count({
      where: { houseId, archivedAt: null, lockedAt: null },
    });

    const { roomCap } = tierCaps(tier as Tier);

    if (!canAddWithinCap(count, roomCap)) {
      throw new ForbiddenException(
        `Your ${tier} plan allows up to ${roomCap} active rooms per house. Upgrade your plan or lock another to add more.`,
      );
    }
  }
}
