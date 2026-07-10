import {
  ConflictException,
  Injectable,
  NotFoundException,
} from '@nestjs/common';
import { Prisma } from '@prisma/client';
import { appendAudit, OwnerAuditAction } from '../common/audit';
import {
  countHouseOccupants,
  OCCUPANT_TENANCIES,
  occupantsFromTenancies,
} from '../common/room-occupancy';
import { PrismaService } from '../prisma/prisma.service';
import { SubscriptionService } from '../subscription/subscription.service';
import { CreateHouseDto, UpdateHouseDto } from './dto/houses.dto';

@Injectable()
export class HousesService {
  constructor(
    private readonly prisma: PrismaService,
    private readonly subscription: SubscriptionService,
  ) {}

  async create(ownerId: string, dto: CreateHouseDto) {
    await this.subscription.assertCanAddHouse(ownerId);
    return this.prisma.boardingHouse.create({
      data: { ownerId, name: dto.name, address: dto.address },
    });
  }

  async list(ownerId: string) {
    const houses = await this.prisma.boardingHouse.findMany({
      where: { ownerId },
      orderBy: { createdAt: 'asc' },
      include: {
        rooms: {
          where: { archivedAt: null },
          select: {
            capacity: true,
            // Occupied slots count active guests too (same definition as the
            // create-tenancy capacity guard).
            tenancies: OCCUPANT_TENANCIES,
          },
        },
      },
    });

    return houses.map(({ rooms, ...house }) => ({
      ...house,
      roomCount: rooms.length,
      totalCapacity: rooms.reduce((sum, r) => sum + r.capacity, 0),
      occupiedSlots: rooms.reduce(
        (sum, r) => sum + occupantsFromTenancies(r.tenancies),
        0,
      ),
    }));
  }

  /**
   * Owner's houses, each with its active rooms nested — collapses the app's
   * N+1 (`GET /houses` then `GET /houses/:id/rooms` per house) into one query.
   * Each house keeps the exact `GET /houses` shape (+ `roomCount`,
   * `totalCapacity`, `occupiedSlots`); each nested room keeps the exact
   * `GET /houses/:houseId/rooms` shape (+ `occupied`). Rooms exclude archived
   * AND locked — stricter than the room-list endpoint, which excludes only
   * archived.
   */
  async overview(ownerId: string) {
    const houses = await this.prisma.boardingHouse.findMany({
      where: { ownerId },
      orderBy: { createdAt: 'asc' },
      include: {
        rooms: {
          where: { archivedAt: null, lockedAt: null },
          orderBy: { name: 'asc' },
          // Guests count toward occupancy — same definition everywhere.
          include: { tenancies: OCCUPANT_TENANCIES },
        },
      },
    });

    return houses.map(({ rooms, ...house }) => ({
      ...house,
      roomCount: rooms.length,
      totalCapacity: rooms.reduce((sum, r) => sum + r.capacity, 0),
      occupiedSlots: rooms.reduce(
        (sum, r) => sum + occupantsFromTenancies(r.tenancies),
        0,
      ),
      rooms: rooms.map(({ tenancies, ...room }) => ({
        ...room,
        occupied: occupantsFromTenancies(tenancies),
      })),
    }));
  }

  async update(ownerId: string, houseId: string, dto: UpdateHouseDto) {
    await this.assertOwned(ownerId, houseId);
    return this.prisma.boardingHouse.update({
      where: { id: houseId },
      data: {
        name: dto.name,
        address: dto.address,
        defaultGuestFee:
          dto.defaultGuestFee !== undefined
            ? new Prisma.Decimal(dto.defaultGuestFee)
            : undefined,
      },
    });
  }

  /**
   * Archive (soft-delete) an empty house. 409s while any room still has an
   * occupying tenancy or active guest, and 409s if already archived (the
   * client should know it is acting on stale state). The occupant re-check and
   * the audit row commit atomically with the update, mirroring ARCHIVE_TENANCY.
   */
  async archive(ownerId: string, houseId: string) {
    const house = await this.assertOwned(ownerId, houseId);
    if (house.archivedAt) {
      throw new ConflictException('House is already archived');
    }
    return this.prisma.$transaction(async (tx) => {
      // Same occupant definition as the create-tenancy guard: non-archived
      // tenancies + active guests, across every room of the house.
      const occupants = await countHouseOccupants(tx, houseId);
      if (occupants > 0) {
        throw new ConflictException(
          'Move out all tenants and guests before archiving this house',
        );
      }
      const updated = await tx.boardingHouse.update({
        where: { id: houseId },
        data: { archivedAt: new Date() },
      });
      await appendAudit(tx, {
        actorId: ownerId,
        action: OwnerAuditAction.ARCHIVE_HOUSE,
        targetType: 'BoardingHouse',
        targetId: houseId,
      });
      return updated;
    });
  }

  /** Freeze owner management of a house and all its rooms (reduces active usage; always allowed). Idempotent. */
  async lock(ownerId: string, houseId: string) {
    const house = await this.assertOwned(ownerId, houseId);
    if (house.lockedAt) return house;
    return this.prisma.boardingHouse.update({
      where: { id: houseId },
      data: { lockedAt: new Date() },
    });
  }

  /** Reclaim an active house slot. Allowed only if it keeps active houses within the plan cap. Idempotent. */
  async unlock(ownerId: string, houseId: string) {
    const house = await this.assertOwned(ownerId, houseId);
    if (!house.lockedAt) return house;
    await this.subscription.assertCanAddHouse(ownerId);
    return this.prisma.boardingHouse.update({
      where: { id: houseId },
      data: { lockedAt: null },
    });
  }

  async assertOwned(ownerId: string, houseId: string) {
    const house = await this.prisma.boardingHouse.findFirst({
      where: { id: houseId, ownerId },
    });
    if (!house) throw new NotFoundException('Boarding house not found');
    return house;
  }
}
