import {
  ConflictException,
  ForbiddenException,
  Injectable,
  NotFoundException,
} from '@nestjs/common';
import { Prisma } from '@prisma/client';
import {
  countRoomOccupants,
  OCCUPANT_TENANCIES,
  occupantsFromTenancies,
} from '../common/room-occupancy';
import { HousesService } from '../houses/houses.service';
import { PrismaService } from '../prisma/prisma.service';
import { SubscriptionService } from '../subscription/subscription.service';
import {
  CreateRoomDto,
  CreateRoomItemDto,
  UpdateRoomDto,
  UpdateRoomItemDto,
} from './dto/rooms.dto';

const OCCUPYING = { status: { not: 'ARCHIVED' as const } };

@Injectable()
export class RoomsService {
  constructor(
    private readonly prisma: PrismaService,
    private readonly housesService: HousesService,
    private readonly subscription: SubscriptionService,
  ) {}

  async create(ownerId: string, houseId: string, dto: CreateRoomDto) {
    const house = await this.housesService.assertOwned(ownerId, houseId);
    if (house.archivedAt) {
      throw new ConflictException('Cannot add a room to an archived house');
    }
    await this.subscription.assertHouseUnlocked(houseId);
    await this.subscription.assertCanAddRoom(ownerId, houseId);
    try {
      return await this.prisma.room.create({
        data: {
          houseId,
          name: dto.name,
          capacity: dto.capacity,
          monthlyRate: new Prisma.Decimal(dto.monthlyRate),
          notes: dto.notes,
        },
      });
    } catch (e) {
      if (
        e instanceof Prisma.PrismaClientKnownRequestError &&
        e.code === 'P2002'
      ) {
        throw new ConflictException(
          'A room with this name already exists in this house',
        );
      }
      throw e;
    }
  }

  async listByHouse(ownerId: string, houseId: string) {
    await this.housesService.assertOwned(ownerId, houseId);
    const rooms = await this.prisma.room.findMany({
      where: { houseId, archivedAt: null },
      orderBy: { name: 'asc' },
      // Same occupant definition as the create-tenancy guard: guests included.
      include: { tenancies: OCCUPANT_TENANCIES },
    });
    return rooms.map(({ tenancies, ...room }) => ({
      ...room,
      occupied: occupantsFromTenancies(tenancies),
    }));
  }

  async detail(ownerId: string, roomId: string) {
    const room = await this.prisma.room.findFirst({
      where: { id: roomId, house: { ownerId } },
      include: {
        house: { select: { id: true, name: true } },
        items: { orderBy: { createdAt: 'asc' } },
        tenancies: {
          where: OCCUPYING,
          orderBy: { createdAt: 'asc' },
          include: {
            user: { select: { id: true, email: true, name: true } },
            invites: {
              where: { usedAt: null, expiresAt: { gt: new Date() } },
              orderBy: { createdAt: 'desc' },
              take: 1,
            },
            // Active guests take a slot — same definition as create-tenancy.
            _count: { select: { guests: { where: { removedAt: null } } } },
          },
        },
      },
    });
    if (!room) throw new NotFoundException('Room not found');

    const { tenancies, ...rest } = room;
    return {
      ...rest,
      occupied: occupantsFromTenancies(tenancies),
      tenancies: tenancies.map(({ invites, _count, ...t }) => ({
        ...t,
        activeInvite: invites[0] ?? null,
      })),
    };
  }

  async update(ownerId: string, roomId: string, dto: UpdateRoomDto) {
    await this.assertOwned(ownerId, roomId);
    await this.subscription.assertRoomUnlocked(roomId);
    if (dto.capacity !== undefined) {
      // Capacity floor: never below the people already in the room
      // (tenancies + active guests — the same count create-tenancy enforces).
      const occupants = await countRoomOccupants(this.prisma, roomId);
      if (dto.capacity < occupants) {
        throw new ConflictException(
          `Capacity cannot be lower than the room's current ${occupants} occupant(s). Move tenants or guests out first.`,
        );
      }
    }
    try {
      return await this.prisma.room.update({
        where: { id: roomId },
        data: {
          ...dto,
          monthlyRate:
            dto.monthlyRate !== undefined
              ? new Prisma.Decimal(dto.monthlyRate)
              : undefined,
          guestFee:
            dto.guestFee !== undefined
              ? new Prisma.Decimal(dto.guestFee)
              : undefined,
        },
      });
    } catch (e) {
      if (
        e instanceof Prisma.PrismaClientKnownRequestError &&
        e.code === 'P2002'
      ) {
        throw new ConflictException(
          'A room with this name already exists in this house',
        );
      }
      throw e;
    }
  }

  async archive(ownerId: string, roomId: string) {
    await this.assertOwned(ownerId, roomId);
    const occupants = await this.prisma.tenancy.count({
      where: { roomId, ...OCCUPYING },
    });
    if (occupants > 0) {
      throw new ConflictException(
        'Move out all tenants before archiving this room',
      );
    }
    return this.prisma.room.update({
      where: { id: roomId },
      data: { archivedAt: new Date() },
    });
  }

  /** Freeze owner management of a room (reduces active usage; always allowed). Idempotent. */
  async lock(ownerId: string, roomId: string) {
    const room = await this.assertOwned(ownerId, roomId);
    if (room.lockedAt) return room;
    return this.prisma.room.update({
      where: { id: roomId },
      data: { lockedAt: new Date() },
    });
  }

  /** Reclaim an active room slot. Allowed only if the parent house is unlocked and the room cap still holds. Idempotent. */
  async unlock(ownerId: string, roomId: string) {
    const room = await this.assertOwned(ownerId, roomId);
    if (!room.lockedAt) return room;

    const house = await this.prisma.boardingHouse.findUnique({
      where: { id: room.houseId },
      select: { lockedAt: true },
    });
    if (house?.lockedAt != null) {
      throw new ForbiddenException('Unlock the boarding house first.');
    }

    await this.subscription.assertCanAddRoom(ownerId, room.houseId);

    return this.prisma.room.update({
      where: { id: roomId },
      data: { lockedAt: null },
    });
  }

  /**
   * Rooms with a free slot, excluding the tenant's own room. Price + availability only.
   *
   * Scoped to the houses of the owner behind the caller's ACTIVE tenancy — a
   * tenant must never see other owners' properties (DESIGN.md "Tenant
   * visibility": a vacancy list of *other rooms*, not a platform-wide index).
   * No ACTIVE tenancy → nothing to advertise. Locked ("parked") houses/rooms
   * are excluded too: assertRoomUnlocked blocks tenancy creation on them, so
   * advertising them would be a dead end.
   */
  async vacancies(tenantUserId: string) {
    const myTenancy = await this.prisma.tenancy.findFirst({
      where: { userId: tenantUserId, status: 'ACTIVE' },
      select: {
        roomId: true,
        room: { select: { house: { select: { ownerId: true } } } },
      },
    });
    if (!myTenancy) return [];

    const rooms = await this.prisma.room.findMany({
      where: {
        archivedAt: null,
        lockedAt: null,
        id: { not: myTenancy.roomId },
        // Archived houses are retired: never advertise their rooms.
        house: {
          ownerId: myTenancy.room.house.ownerId,
          lockedAt: null,
          archivedAt: null,
        },
      },
      orderBy: { name: 'asc' },
      include: {
        house: { select: { name: true } },
        // Free-slot math counts guests too — otherwise the list advertises
        // slots that create-tenancy's capacity guard would reject.
        tenancies: OCCUPANT_TENANCIES,
      },
    });

    return rooms
      .map((r) => ({ room: r, occupants: occupantsFromTenancies(r.tenancies) }))
      .filter(({ room, occupants }) => occupants < room.capacity)
      .map(({ room, occupants }) => ({
        id: room.id,
        name: room.name,
        houseName: room.house.name,
        capacity: room.capacity,
        freeSlots: room.capacity - occupants,
        monthlyRate: room.monthlyRate,
      }));
  }

  async addItem(ownerId: string, roomId: string, dto: CreateRoomItemDto) {
    await this.assertOwned(ownerId, roomId);
    return this.prisma.roomItem.create({ data: { roomId, ...dto } });
  }

  async updateItem(ownerId: string, itemId: string, dto: UpdateRoomItemDto) {
    await this.assertItemOwned(ownerId, itemId);
    return this.prisma.roomItem.update({ where: { id: itemId }, data: dto });
  }

  async removeItem(ownerId: string, itemId: string) {
    await this.assertItemOwned(ownerId, itemId);
    await this.prisma.roomItem.delete({ where: { id: itemId } });
  }

  async assertOwned(ownerId: string, roomId: string) {
    const room = await this.prisma.room.findFirst({
      where: { id: roomId, house: { ownerId } },
      // Carried so room-level callers (create-tenancy, invites) can 409 on an
      // archived parent house without a second query.
      include: { house: { select: { archivedAt: true } } },
    });
    if (!room) throw new NotFoundException('Room not found');
    return room;
  }

  private async assertItemOwned(ownerId: string, itemId: string) {
    const item = await this.prisma.roomItem.findFirst({
      where: { id: itemId, room: { house: { ownerId } } },
    });
    if (!item) throw new NotFoundException('Room item not found');
    return item;
  }
}
