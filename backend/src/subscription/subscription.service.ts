import {
  BadRequestException,
  ConflictException,
  ForbiddenException,
  Injectable,
  NotFoundException,
} from '@nestjs/common';
import { Role, Tier, TenancyStatus, UpgradeRequestStatus } from '@prisma/client';
import { NotificationType } from '../notifications/notification-types';
import { NotificationsService } from '../notifications/notifications.service';
import { PrismaService } from '../prisma/prisma.service';
import { RequestUpgradeDto } from './dto/subscription.dto';
import { canAddWithinCap, isOverCap, tierCaps } from './tier-config';
import { isUpgrade } from './tier-sizing';

@Injectable()
export class SubscriptionService {
  constructor(
    private readonly prisma: PrismaService,
    private readonly notifications: NotificationsService,
  ) {}

  async ownerTier(ownerId: string): Promise<Tier> {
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

  /**
   * Owner self-service: lock a boarding house to drop it below the active cap.
   * Only a vacant house (no live tenancy in any room) may be locked, so a
   * locked house never strands a billed-but-frozen tenant.
   */
  async lockHouse(ownerId: string, houseId: string) {
    const house = await this.prisma.boardingHouse.findFirst({
      where: { id: houseId, ownerId },
      select: {
        id: true,
        lockedAt: true,
        rooms: {
          where: {
            archivedAt: null,
            tenancies: {
              some: {
                status: { in: [TenancyStatus.ACTIVE, TenancyStatus.INVITED] },
              },
            },
          },
          select: { id: true },
          take: 1,
        },
      },
    });
    if (!house) throw new NotFoundException('Boarding house not found.');
    if (house.rooms.length > 0) {
      throw new ConflictException(
        'This house has active tenants. Move them out first, or lock a different unit.',
      );
    }
    await this.prisma.boardingHouse.update({
      where: { id: houseId },
      data: { lockedAt: new Date() },
    });
    return this.getOwnerSubscription(ownerId);
  }

  /**
   * Owner self-service: unlock a house (reactivate it). Allowed only if the
   * active house count stays within the plan cap — unlock == "add an active
   * house back", so it reuses canAddWithinCap.
   */
  async unlockHouse(ownerId: string, houseId: string) {
    const house = await this.prisma.boardingHouse.findFirst({
      where: { id: houseId, ownerId },
      select: { id: true, lockedAt: true },
    });
    if (!house) throw new NotFoundException('Boarding house not found.');
    if (house.lockedAt === null) return this.getOwnerSubscription(ownerId);

    const tier = await this.ownerTier(ownerId);
    const activeHouses = await this.prisma.boardingHouse.count({
      where: { ownerId, lockedAt: null },
    });
    if (!canAddWithinCap(activeHouses, tierCaps(tier).houseCap)) {
      throw new ForbiddenException(
        'Unlocking this house would exceed your plan limit. Lock another house or upgrade your plan first.',
      );
    }
    await this.prisma.boardingHouse.update({
      where: { id: houseId },
      data: { lockedAt: null },
    });
    return this.getOwnerSubscription(ownerId);
  }

  /**
   * Owner self-service: lock a room. Vacant-only, same rationale as lockHouse.
   */
  async lockRoom(ownerId: string, roomId: string) {
    const room = await this.prisma.room.findFirst({
      where: { id: roomId, house: { ownerId } },
      select: {
        id: true,
        tenancies: {
          where: {
            status: { in: [TenancyStatus.ACTIVE, TenancyStatus.INVITED] },
          },
          select: { id: true },
          take: 1,
        },
      },
    });
    if (!room) throw new NotFoundException('Room not found.');
    if (room.tenancies.length > 0) {
      throw new ConflictException(
        'This room has an active tenant. Move them out first, or lock a different unit.',
      );
    }
    await this.prisma.room.update({
      where: { id: roomId },
      data: { lockedAt: new Date() },
    });
    return this.getOwnerSubscription(ownerId);
  }

  /**
   * Owner self-service: unlock a room. Blocked while its parent house is locked
   * (unlock the house first); otherwise cap-gated by the per-house room cap.
   */
  async unlockRoom(ownerId: string, roomId: string) {
    const room = await this.prisma.room.findFirst({
      where: { id: roomId, house: { ownerId } },
      select: {
        id: true,
        lockedAt: true,
        houseId: true,
        house: { select: { lockedAt: true } },
      },
    });
    if (!room) throw new NotFoundException('Room not found.');
    if (room.lockedAt === null) return this.getOwnerSubscription(ownerId);
    if (room.house.lockedAt !== null) {
      throw new ForbiddenException(
        "This room's house is locked. Unlock the house first.",
      );
    }

    const tier = await this.ownerTier(ownerId);
    const activeRooms = await this.prisma.room.count({
      where: { houseId: room.houseId, archivedAt: null, lockedAt: null },
    });
    if (!canAddWithinCap(activeRooms, tierCaps(tier).roomCap)) {
      throw new ForbiddenException(
        'Unlocking this room would exceed your plan limit. Lock another room or upgrade your plan first.',
      );
    }
    await this.prisma.room.update({
      where: { id: roomId },
      data: { lockedAt: null },
    });
    return this.getOwnerSubscription(ownerId);
  }

  /**
   * Owner-facing snapshot: current tier, caps, and active usage per house —
   * feeds the in-app usage view and upsell. Active = unlocked, unarchived.
   */
  async getOwnerSubscription(ownerId: string) {
    const owner = await this.prisma.user.findUniqueOrThrow({
      where: { id: ownerId },
      select: { tier: true, tierPaidThru: true },
    });
    const houses = await this.prisma.boardingHouse.findMany({
      where: { ownerId },
      orderBy: { createdAt: 'asc' },
      select: {
        id: true,
        name: true,
        lockedAt: true,
        rooms: {
          where: { archivedAt: null },
          orderBy: { name: 'asc' },
          select: {
            id: true,
            name: true,
            lockedAt: true,
            tenancies: {
              where: {
                status: { in: [TenancyStatus.ACTIVE, TenancyStatus.INVITED] },
              },
              select: { id: true },
              take: 1,
            },
          },
        },
      },
    });

    const caps = tierCaps(owner.tier);
    const houseUsage = houses.map((h) => {
      const rooms = h.rooms.map((r) => ({
        id: r.id,
        name: r.name,
        locked: r.lockedAt !== null,
        occupied: r.tenancies.length > 0,
      }));
      const activeRooms = rooms.filter((r) => !r.locked).length;
      return {
        id: h.id,
        name: h.name,
        locked: h.lockedAt !== null,
        occupied: rooms.some((r) => r.occupied),
        activeRooms,
        rooms,
      };
    });
    const activeHouses = houseUsage.filter((h) => !h.locked).length;
    const overCap =
      isOverCap(activeHouses, caps.houseCap) ||
      houseUsage.some(
        (h) => !h.locked && isOverCap(h.activeRooms, caps.roomCap),
      );

    return {
      tier: owner.tier,
      tierPaidThru: owner.tierPaidThru,
      caps,
      usage: { activeHouses, totalHouses: houses.length, houses: houseUsage },
      overCap,
    };
  }

  /**
   * Owner requests a higher tier (admin fulfils it offline). Reuses the
   * owner's open request so they can't pile up duplicates, and pings admins.
   */
  async requestUpgrade(ownerId: string, dto: RequestUpgradeDto) {
    const owner = await this.prisma.user.findUniqueOrThrow({
      where: { id: ownerId },
      select: { tier: true, name: true },
    });
    if (!isUpgrade(owner.tier, dto.requestedTier)) {
      throw new BadRequestException(
        `You're already on ${owner.tier}. Pick a higher tier to request an upgrade.`,
      );
    }

    const open = await this.prisma.upgradeRequest.findFirst({
      where: { ownerId, status: UpgradeRequestStatus.PENDING },
      select: { id: true },
    });
    const request = open
      ? await this.prisma.upgradeRequest.update({
          where: { id: open.id },
          data: { requestedTier: dto.requestedTier, note: dto.note ?? null },
        })
      : await this.prisma.upgradeRequest.create({
          data: {
            ownerId,
            requestedTier: dto.requestedTier,
            note: dto.note,
          },
        });

    await this.notifyAdmins(owner.name, dto.requestedTier);
    return request;
  }

  /**
   * Fan an upgrade-request notification out to every admin — through
   * NotificationsService.create so the type is checked against the
   * NotificationType map and each admin gets the push/email delivery path,
   * not just a silent DB row.
   */
  private async notifyAdmins(ownerName: string, requestedTier: Tier) {
    const admins = await this.prisma.user.findMany({
      where: { role: Role.ADMIN },
      select: { id: true },
    });
    for (const admin of admins) {
      await this.notifications.create({
        userId: admin.id,
        type: NotificationType.UPGRADE_REQUESTED,
        title: 'Tier upgrade requested',
        body: `${ownerName} requested an upgrade to ${requestedTier}.`,
      });
    }
  }
}
