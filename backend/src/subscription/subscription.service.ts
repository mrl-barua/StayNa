import {
  BadRequestException,
  ConflictException,
  ForbiddenException,
  Injectable,
  NotFoundException,
} from '@nestjs/common';
import { Role, Tier, TenancyStatus, UpgradeRequestStatus } from '@prisma/client';
import { appendAudit, OwnerAuditAction } from '../common/audit';
import { NotificationType } from '../notifications/notification-types';
import { NotificationsService } from '../notifications/notifications.service';
import { PrismaService } from '../prisma/prisma.service';
import { RequestDowngradeDto, RequestUpgradeDto } from './dto/subscription.dto';
import { canAddWithinCap, isOverCap, tierCaps } from './tier-config';
import { isUpgrade, tierRank } from './tier-sizing';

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
      select: { tier: true, tierPaidThru: true, subscriptionCancelledAt: true },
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
      // cancelsAt mirrors tierPaidThru: null means "ends at next daily run"
      // (the auto-downgrade cron acts as soon as it sees no paid-through date).
      cancelAtPeriodEnd: Boolean(owner.subscriptionCancelledAt),
      cancelsAt: owner.tierPaidThru,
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

    await this.notifyAllAdmins(
      NotificationType.UPGRADE_REQUESTED,
      'Tier upgrade requested',
      `${owner.name} requested an upgrade to ${dto.requestedTier}.`,
    );
    return request;
  }

  /**
   * Owner requests a lower tier (admin fulfils it offline — refund/proration
   * is handled outside the app). Mirrors requestUpgrade's reuse-open-request
   * semantics: one open UpgradeRequest per owner, whichever direction.
   */
  async requestDowngrade(ownerId: string, dto: RequestDowngradeDto) {
    const owner = await this.prisma.user.findUniqueOrThrow({
      where: { id: ownerId },
      select: { tier: true, name: true },
    });
    if (tierRank(dto.requestedTier) >= tierRank(owner.tier)) {
      throw new ConflictException(
        `You're already on ${owner.tier}. Pick a lower tier to request a downgrade.`,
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

    await this.notifyAllAdmins(
      NotificationType.DOWNGRADE_REQUESTED,
      'Tier downgrade requested',
      `${owner.name} requested a downgrade to ${dto.requestedTier}.`,
    );
    return request;
  }

  /**
   * Owner cancels at period end: the tier keeps working through
   * `tierPaidThru` (or immediately, if there's no paid-through date), and the
   * daily maintenance cron auto-downgrades to FREE once that lapses. The
   * decision + its audit row commit together, same as the payment-decision
   * money path.
   */
  async cancelSubscription(ownerId: string) {
    const owner = await this.prisma.user.findUniqueOrThrow({
      where: { id: ownerId },
      select: { tier: true, subscriptionCancelledAt: true },
    });
    if (owner.tier === Tier.FREE) {
      throw new ConflictException('You have no active subscription to cancel.');
    }
    if (owner.subscriptionCancelledAt !== null) {
      throw new ConflictException(
        'Your subscription is already set to cancel at period end.',
      );
    }

    await this.prisma.$transaction(async (tx) => {
      await tx.user.update({
        where: { id: ownerId },
        data: { subscriptionCancelledAt: new Date() },
      });
      await appendAudit(tx, {
        actorId: ownerId,
        action: OwnerAuditAction.CANCEL_SUBSCRIPTION,
        targetType: 'User',
        targetId: ownerId,
      });
    });

    await this.notifyAllAdmins(
      NotificationType.SUBSCRIPTION_CANCELLED,
      'Subscription cancelled',
      `An owner cancelled their ${owner.tier} subscription (effective at period end).`,
    );
    return this.getOwnerSubscription(ownerId);
  }

  /** Owner reverses a pending cancellation before it takes effect. */
  async resumeSubscription(ownerId: string) {
    const owner = await this.prisma.user.findUniqueOrThrow({
      where: { id: ownerId },
      select: { subscriptionCancelledAt: true },
    });
    if (owner.subscriptionCancelledAt === null) {
      throw new ConflictException('Your subscription is not set to cancel.');
    }

    await this.prisma.$transaction(async (tx) => {
      await tx.user.update({
        where: { id: ownerId },
        data: { subscriptionCancelledAt: null },
      });
      await appendAudit(tx, {
        actorId: ownerId,
        action: OwnerAuditAction.RESUME_SUBSCRIPTION,
        targetType: 'User',
        targetId: ownerId,
      });
    });

    return this.getOwnerSubscription(ownerId);
  }

  /**
   * Daily-cron entry point: an owner whose cancelled subscription has lapsed
   * past its paid-through date drops to FREE, then any vacant unit left over
   * the new (FREE) cap is auto-locked. Notifies the owner once it's done.
   * Called only from MaintenanceCron, one owner at a time — not itself
   * advisory-locked (the cron's own withCronLock already serializes the run).
   */
  async autoDowngradeOwner(ownerId: string) {
    const owner = await this.prisma.user.findUniqueOrThrow({
      where: { id: ownerId },
      select: { tier: true },
    });
    const fromTier = owner.tier;

    await this.prisma.$transaction(async (tx) => {
      await tx.user.update({
        where: { id: ownerId },
        data: { tier: Tier.FREE, tierPaidThru: null, subscriptionCancelledAt: null },
      });
    });

    const lockSummary = await this.autoLockOverCap(ownerId);

    await appendAudit(this.prisma, {
      actorId: ownerId,
      action: OwnerAuditAction.AUTO_DOWNGRADE,
      targetType: 'User',
      targetId: ownerId,
      metadata: { fromTier, toTier: Tier.FREE, system: true, ...lockSummary },
    });

    const lockedCount =
      lockSummary.lockedHouseIds.length + lockSummary.lockedRoomIds.length;
    await this.notifications.create({
      userId: ownerId,
      type: NotificationType.SUBSCRIPTION_ENDED,
      title: 'Your subscription has ended',
      body:
        'Your subscription has ended — your plan is now Free.' +
        (lockedCount > 0
          ? ` ${lockedCount} vacant unit${lockedCount === 1 ? '' : 's'} over the Free plan's limit ${
              lockedCount === 1 ? 'was' : 'were'
            } locked.`
          : ''),
    });

    return lockSummary;
  }

  /**
   * Locks vacant units back within the owner's *current* tier caps — called
   * right after a downgrade (auto, at period end, or an admin's manual
   * setSubscription/lock-over-cap action) so a lapsed/lowered plan doesn't
   * silently leave the owner miles over cap. Keeps the oldest houses/rooms
   * active and locks the newest ones beyond the cap; an occupied unit is
   * never auto-locked (the owner/admin resolves those manually) — it's
   * reported in `skippedOccupiedHouseIds`/`skippedOccupiedRoomIds` instead,
   * and `stillOverCap` can stay true.
   */
  async autoLockOverCap(ownerId: string): Promise<{
    lockedHouseIds: string[];
    lockedRoomIds: string[];
    skippedOccupiedHouseIds: string[];
    skippedOccupiedRoomIds: string[];
    stillOverCap: boolean;
  }> {
    const tier = await this.ownerTier(ownerId);
    const { houseCap, roomCap } = tierCaps(tier);

    const lockedHouseIds: string[] = [];
    const lockedRoomIds: string[] = [];
    const skippedOccupiedHouseIds: string[] = [];
    const skippedOccupiedRoomIds: string[] = [];

    if (houseCap !== null) {
      const houses = await this.prisma.boardingHouse.findMany({
        where: { ownerId, lockedAt: null },
        orderBy: { createdAt: 'asc' },
        select: {
          id: true,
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
      // Keep the oldest `houseCap` houses; among the newer overflow, lock the
      // vacant ones (an occupied house is skipped, left over cap).
      for (const house of houses.slice(houseCap)) {
        if (house.rooms.length > 0) {
          skippedOccupiedHouseIds.push(house.id);
          continue;
        }
        await this.prisma.boardingHouse.update({
          where: { id: house.id },
          data: { lockedAt: new Date() },
        });
        lockedHouseIds.push(house.id);
      }
    }

    if (roomCap !== null) {
      // Only houses still unlocked after the pass above — rooms under a
      // (newly or already) locked house are frozen with it, not individually
      // auto-locked.
      const unlockedHouses = await this.prisma.boardingHouse.findMany({
        where: { ownerId, lockedAt: null },
        select: { id: true },
      });
      for (const { id: houseId } of unlockedHouses) {
        const rooms = await this.prisma.room.findMany({
          where: { houseId, archivedAt: null, lockedAt: null },
          orderBy: { createdAt: 'asc' },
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
        for (const room of rooms.slice(roomCap)) {
          if (room.tenancies.length > 0) {
            skippedOccupiedRoomIds.push(room.id);
            continue;
          }
          await this.prisma.room.update({
            where: { id: room.id },
            data: { lockedAt: new Date() },
          });
          lockedRoomIds.push(room.id);
        }
      }
    }

    const snapshot = await this.getOwnerSubscription(ownerId);
    return {
      lockedHouseIds,
      lockedRoomIds,
      skippedOccupiedHouseIds,
      skippedOccupiedRoomIds,
      stillOverCap: snapshot.overCap,
    };
  }

  /**
   * Admin: lock a house by id — no owner-scoping (admin acts across every
   * owner). Same vacant-only guard as the owner self-service `lockHouse`
   * (an occupied house cannot be locked, 409), plus an explicit
   * already-locked guard: admin actions surface "already locked" as a
   * conflict rather than silently re-stamping the timestamp the way the
   * owner path does.
   */
  async adminLockHouse(houseId: string) {
    const house = await this.prisma.boardingHouse.findUnique({
      where: { id: houseId },
      select: {
        id: true,
        name: true,
        ownerId: true,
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
    if (house.lockedAt !== null) {
      throw new ConflictException('This boarding house is already locked.');
    }
    if (house.rooms.length > 0) {
      throw new ConflictException(
        'This house has active tenants. Move them out first, or lock a different unit.',
      );
    }
    return this.prisma.boardingHouse.update({
      where: { id: houseId },
      data: { lockedAt: new Date() },
      select: { id: true, name: true, ownerId: true, lockedAt: true },
    });
  }

  /**
   * Admin: unlock a house by id. Cap-gated like the owner path — unlocking
   * must not push the owner's active-house count over their current tier's
   * cap; an already-unlocked house is a 409, not a silent no-op.
   */
  async adminUnlockHouse(houseId: string) {
    const house = await this.prisma.boardingHouse.findUnique({
      where: { id: houseId },
      select: { id: true, name: true, ownerId: true, lockedAt: true },
    });
    if (!house) throw new NotFoundException('Boarding house not found.');
    if (house.lockedAt === null) {
      throw new ConflictException('This boarding house is already unlocked.');
    }
    const tier = await this.ownerTier(house.ownerId);
    const activeHouses = await this.prisma.boardingHouse.count({
      where: { ownerId: house.ownerId, lockedAt: null },
    });
    if (!canAddWithinCap(activeHouses, tierCaps(tier).houseCap)) {
      throw new ForbiddenException(
        "Unlocking this house would exceed the owner's plan limit. Lock another house, or raise their tier first.",
      );
    }
    return this.prisma.boardingHouse.update({
      where: { id: houseId },
      data: { lockedAt: null },
      select: { id: true, name: true, ownerId: true, lockedAt: true },
    });
  }

  /** Admin: lock a room by id. Vacant-only, same rationale as adminLockHouse. */
  async adminLockRoom(roomId: string) {
    const room = await this.prisma.room.findUnique({
      where: { id: roomId },
      select: {
        id: true,
        name: true,
        houseId: true,
        lockedAt: true,
        house: { select: { ownerId: true } },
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
    if (room.lockedAt !== null) {
      throw new ConflictException('This room is already locked.');
    }
    if (room.tenancies.length > 0) {
      throw new ConflictException(
        'This room has an active tenant. Move them out first, or lock a different unit.',
      );
    }
    const updated = await this.prisma.room.update({
      where: { id: roomId },
      data: { lockedAt: new Date() },
      select: { id: true, name: true, houseId: true, lockedAt: true },
    });
    return { ...updated, ownerId: room.house.ownerId };
  }

  /**
   * Admin: unlock a room by id. Blocked while its parent house is locked
   * (unlock the house first, same as the owner path), then cap-gated by the
   * per-house room cap; an already-unlocked room is a 409.
   */
  async adminUnlockRoom(roomId: string) {
    const room = await this.prisma.room.findUnique({
      where: { id: roomId },
      select: {
        id: true,
        name: true,
        houseId: true,
        lockedAt: true,
        house: { select: { ownerId: true, lockedAt: true } },
      },
    });
    if (!room) throw new NotFoundException('Room not found.');
    if (room.lockedAt === null) {
      throw new ConflictException('This room is already unlocked.');
    }
    if (room.house.lockedAt !== null) {
      throw new ForbiddenException(
        "This room's house is locked. Unlock the house first.",
      );
    }
    const tier = await this.ownerTier(room.house.ownerId);
    const activeRooms = await this.prisma.room.count({
      where: { houseId: room.houseId, archivedAt: null, lockedAt: null },
    });
    if (!canAddWithinCap(activeRooms, tierCaps(tier).roomCap)) {
      throw new ForbiddenException(
        "Unlocking this room would exceed the owner's plan limit for this house. Lock another room, or raise their tier first.",
      );
    }
    const updated = await this.prisma.room.update({
      where: { id: roomId },
      data: { lockedAt: null },
      select: { id: true, name: true, houseId: true, lockedAt: true },
    });
    return { ...updated, ownerId: room.house.ownerId };
  }

  /**
   * Fan a notification out to every admin — through NotificationsService.create
   * so the type is checked against the NotificationType map and each admin gets
   * the push/email delivery path, not just a silent DB row.
   */
  private async notifyAllAdmins(
    type: NotificationType,
    title: string,
    body: string,
  ) {
    const admins = await this.prisma.user.findMany({
      where: { role: Role.ADMIN },
      select: { id: true },
    });
    for (const admin of admins) {
      await this.notifications.create({ userId: admin.id, type, title, body });
    }
  }
}
