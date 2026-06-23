import {
  ConflictException,
  Injectable,
  NotFoundException,
} from '@nestjs/common';
import { Prisma, TenancyStatus } from '@prisma/client';
import { randomInt } from 'crypto';
import { BrandingService } from '../branding/branding.service';
import { PrismaService } from '../prisma/prisma.service';
import { RoomsService } from '../rooms/rooms.service';
import { SubscriptionService } from '../subscription/subscription.service';
import {
  ArchiveTenancyDto,
  CreateTenancyDto,
  UpdateTenancyDto,
} from './dto/tenancies.dto';
import { countRoomOccupants } from '../common/room-occupancy';

// No 0/O/1/I/L — codes are read aloud or retyped from a chat message.
const CODE_ALPHABET = 'ABCDEFGHJKMNPQRSTUVWXYZ23456789';
const CODE_LENGTH = 8;
const INVITE_TTL_DAYS = 7;

const OCCUPYING = { status: { not: TenancyStatus.ARCHIVED } };

@Injectable()
export class TenanciesService {
  constructor(
    private readonly prisma: PrismaService,
    private readonly roomsService: RoomsService,
    private readonly subscription: SubscriptionService,
    private readonly branding: BrandingService,
  ) {}

  async create(ownerId: string, roomId: string, dto: CreateTenancyDto) {
    const room = await this.roomsService.assertOwned(ownerId, roomId);
    if (room.archivedAt) {
      throw new ConflictException('Cannot add a tenant to an archived room');
    }
    await this.subscription.assertRoomUnlocked(roomId);

    return this.prisma.$transaction(async (tx) => {
      const occupants = await countRoomOccupants(tx, roomId);
      if (occupants >= room.capacity) {
        throw new ConflictException(
          `Room is full (${occupants}/${room.capacity} slots taken)`,
        );
      }

      const tenancy = await tx.tenancy.create({
        data: {
          roomId,
          tenantName: dto.tenantName,
          monthlyRent: new Prisma.Decimal(dto.monthlyRent),
          dueDay: dto.dueDay,
          moveIn: new Date(dto.moveIn),
          depositHeld: new Prisma.Decimal(dto.depositHeld ?? 0),
          advanceHeld: new Prisma.Decimal(dto.advanceHeld ?? 0),
        },
      });

      const invite = await tx.inviteCode.create({
        data: {
          tenancyId: tenancy.id,
          code: this.generateCode(),
          expiresAt: this.inviteExpiry(),
        },
      });

      return { ...tenancy, activeInvite: invite };
    });
  }

  /** Replaces any unused invite with a fresh code (e.g. expired or lost). */
  async regenerateInvite(ownerId: string, tenancyId: string) {
    const tenancy = await this.assertOwned(ownerId, tenancyId);
    if (tenancy.status !== TenancyStatus.INVITED) {
      throw new ConflictException(
        'This tenancy is no longer awaiting registration',
      );
    }
    return this.prisma.$transaction(async (tx) => {
      await tx.inviteCode.deleteMany({
        where: { tenancyId, usedAt: null },
      });
      return tx.inviteCode.create({
        data: {
          tenancyId,
          code: this.generateCode(),
          expiresAt: this.inviteExpiry(),
        },
      });
    });
  }

  async list(ownerId: string, status?: TenancyStatus) {
    return this.prisma.tenancy.findMany({
      where: {
        room: { house: { ownerId } },
        ...(status ? { status } : {}),
      },
      orderBy: { createdAt: 'desc' },
      include: {
        room: {
          select: {
            id: true,
            name: true,
            house: { select: { id: true, name: true } },
          },
        },
        user: { select: { id: true, email: true, name: true } },
      },
    });
  }

  async detail(ownerId: string, tenancyId: string) {
    const tenancy = await this.prisma.tenancy.findFirst({
      where: { id: tenancyId, room: { house: { ownerId } } },
      include: {
        room: {
          select: {
            id: true,
            name: true,
            house: { select: { id: true, name: true } },
          },
        },
        user: {
          select: {
            id: true,
            email: true,
            name: true,
            phone: true,
            // Owner-only view: owner-managed fields they entered for this
            // tenant. NEVER add these to list() or any tenant-facing response.
            avatarPath: true,
            permanentAddress: true,
            idType: true,
            idNumber: true,
          },
        },
        invites: {
          where: { usedAt: null, expiresAt: { gt: new Date() } },
          orderBy: { createdAt: 'desc' },
          take: 1,
        },
      },
    });
    if (!tenancy) throw new NotFoundException('Tenancy not found');
    const { invites, ...rest } = tenancy;
    return { ...rest, activeInvite: invites[0] ?? null };
  }

  async update(ownerId: string, tenancyId: string, dto: UpdateTenancyDto) {
    const tenancy = await this.assertOwned(ownerId, tenancyId);
    if (tenancy.status === TenancyStatus.ARCHIVED) {
      throw new ConflictException('Archived tenancies cannot be edited');
    }
    await this.subscription.assertRoomUnlocked(tenancy.roomId);
    return this.prisma.tenancy.update({
      where: { id: tenancyId },
      data: {
        tenantName: dto.tenantName,
        dueDay: dto.dueDay,
        monthlyRent:
          dto.monthlyRent !== undefined
            ? new Prisma.Decimal(dto.monthlyRent)
            : undefined,
        depositHeld:
          dto.depositHeld !== undefined
            ? new Prisma.Decimal(dto.depositHeld)
            : undefined,
        advanceHeld:
          dto.advanceHeld !== undefined
            ? new Prisma.Decimal(dto.advanceHeld)
            : undefined,
      },
    });
  }

  /** Move-out: frees the room slot, keeps all history. */
  async archive(ownerId: string, tenancyId: string, dto: ArchiveTenancyDto) {
    const tenancy = await this.assertOwned(ownerId, tenancyId);
    if (tenancy.status === TenancyStatus.ARCHIVED) {
      throw new ConflictException('Tenancy is already archived');
    }
    return this.prisma.$transaction(async (tx) => {
      await tx.inviteCode.deleteMany({
        where: { tenancyId, usedAt: null },
      });
      return tx.tenancy.update({
        where: { id: tenancyId },
        data: {
          status: TenancyStatus.ARCHIVED,
          moveOut: dto.moveOut ? new Date(dto.moveOut) : new Date(),
          moveOutNote: dto.moveOutNote,
        },
      });
    });
  }

  /** The logged-in tenant's own room: full detail per DESIGN.md. */
  async me(userId: string) {
    const tenancy = await this.prisma.tenancy.findFirst({
      where: { userId, status: TenancyStatus.ACTIVE },
      include: {
        room: {
          include: {
            house: { select: { name: true, address: true, ownerId: true, orderingEnabled: true } },
            items: { orderBy: { createdAt: 'asc' } },
            _count: { select: { tenancies: { where: OCCUPYING } } },
          },
        },
      },
    });
    if (!tenancy) {
      throw new NotFoundException('No active tenancy for this account');
    }

    const { room, ...rest } = tenancy;
    const { _count, house, ...roomRest } = room;
    // Propagate the landlord's app brand to the tenant. ownerId is selected
    // only to resolve this and is not leaked in the response.
    const branding = await this.branding.resolveForOwner(house.ownerId);
    return {
      ...rest,
      room: {
        ...roomRest,
        houseName: house.name,
        houseAddress: house.address,
        orderingEnabled: house.orderingEnabled,
        occupied: _count.tenancies,
      },
      branding,
    };
  }

  private async assertOwned(ownerId: string, tenancyId: string) {
    const tenancy = await this.prisma.tenancy.findFirst({
      where: { id: tenancyId, room: { house: { ownerId } } },
    });
    if (!tenancy) throw new NotFoundException('Tenancy not found');
    return tenancy;
  }

  private generateCode(): string {
    return Array.from(
      { length: CODE_LENGTH },
      () => CODE_ALPHABET[randomInt(CODE_ALPHABET.length)],
    ).join('');
  }

  private inviteExpiry(): Date {
    return new Date(Date.now() + INVITE_TTL_DAYS * 24 * 60 * 60 * 1000);
  }
}
