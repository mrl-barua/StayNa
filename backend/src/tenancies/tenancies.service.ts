import {
  ConflictException,
  Injectable,
  NotFoundException,
} from '@nestjs/common';
import { ConfigService } from '@nestjs/config';
import { BillType, PaymentStatus, Prisma, TenancyStatus } from '@prisma/client';
import { randomInt } from 'crypto';
import { BillsService } from '../bills/bills.service';
import { BrandingService } from '../branding/branding.service';
import { PrismaService } from '../prisma/prisma.service';
import { RoomsService } from '../rooms/rooms.service';
import { SubscriptionService } from '../subscription/subscription.service';
import {
  ArchiveTenancyDto,
  CreateTenancyDto,
  ListInvitesQueryDto,
  UpdateTenancyDto,
} from './dto/tenancies.dto';
import type { InviteStatus } from './dto/tenancies.dto';
import { appendAudit, OwnerAuditAction } from '../common/audit';
import {
  countRoomOccupants,
  OCCUPANT_TENANCIES,
  occupantsFromTenancies,
} from '../common/room-occupancy';
import { runSerializable } from '../common/serializable-transaction';

// No 0/O/1/I/L — codes are read aloud or retyped from a chat message.
const CODE_ALPHABET = 'ABCDEFGHJKMNPQRSTUVWXYZ23456789';
const CODE_LENGTH = 8;
/** Fallback when INVITE_CODE_TTL_HOURS is unset/invalid: 7 days, as before. */
const DEFAULT_INVITE_TTL_HOURS = 7 * 24;

@Injectable()
export class TenanciesService {
  constructor(
    private readonly prisma: PrismaService,
    private readonly roomsService: RoomsService,
    private readonly subscription: SubscriptionService,
    private readonly branding: BrandingService,
    private readonly bills: BillsService,
    private readonly config: ConfigService,
  ) {}

  async create(ownerId: string, roomId: string, dto: CreateTenancyDto) {
    const room = await this.roomsService.assertOwned(ownerId, roomId);
    if (room.house.archivedAt) {
      throw new ConflictException('Cannot add a tenant to an archived house');
    }
    if (room.archivedAt) {
      throw new ConflictException('Cannot add a tenant to an archived room');
    }
    await this.subscription.assertRoomUnlocked(roomId);

    // SERIALIZABLE so two concurrent creates can't both pass the capacity
    // check; the losing transaction retries once, then 409s.
    return runSerializable(
      this.prisma,
      async (tx) => {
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
      },
      'Another update filled this room at the same time — please try again.',
    );
  }

  /** Replaces any unused invite with a fresh code (e.g. expired or lost). */
  async regenerateInvite(ownerId: string, tenancyId: string) {
    const tenancy = await this.assertOwned(ownerId, tenancyId);
    if (tenancy.room.house.archivedAt) {
      throw new ConflictException(
        'Cannot issue an invite under an archived house',
      );
    }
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

  /**
   * Every invite code across the owner's houses, newest first, each with a
   * derived lifecycle status (used → expired → active; never stored). Optional
   * `status`/`houseId` filters are additive; ownership stays in the same where
   * (IDOR-safe: a foreign houseId just matches nothing). Old codes are
   * eventually removed by the retention cron.
   */
  async listInvites(ownerId: string, query: ListInvitesQueryDto = {}) {
    const now = new Date();
    const invites = await this.prisma.inviteCode.findMany({
      where: {
        tenancy: {
          room: {
            ...(query.houseId ? { houseId: query.houseId } : {}),
            house: { ownerId },
          },
        },
        ...(query.status === 'used' ? { usedAt: { not: null } } : {}),
        ...(query.status === 'active'
          ? { usedAt: null, expiresAt: { gt: now } }
          : {}),
        ...(query.status === 'expired'
          ? { usedAt: null, expiresAt: { lte: now } }
          : {}),
      },
      orderBy: { createdAt: 'desc' },
      include: {
        tenancy: {
          select: {
            id: true,
            tenantName: true,
            status: true,
            room: {
              select: {
                id: true,
                name: true,
                house: { select: { id: true, name: true } },
              },
            },
          },
        },
      },
    });
    return invites.map((invite) => ({
      ...invite,
      status: this.inviteStatus(invite, now),
    }));
  }

  /**
   * Revoke (delete) an UNUSED invite code so it can no longer register anyone.
   * Used codes are history and stay; the conditional delete makes a race with
   * a concurrent registration safe — whoever used the code first wins.
   */
  async revokeInvite(ownerId: string, inviteId: string) {
    const invite = await this.prisma.inviteCode.findFirst({
      where: { id: inviteId, tenancy: { room: { house: { ownerId } } } },
      select: { id: true, usedAt: true },
    });
    if (!invite) throw new NotFoundException('Invite code not found');
    if (invite.usedAt) {
      throw new ConflictException(
        'This invite code has already been used and cannot be revoked',
      );
    }
    const { count } = await this.prisma.inviteCode.deleteMany({
      where: { id: inviteId, usedAt: null },
    });
    if (count === 0) {
      // Lost the race: the tenant registered with it between check and delete.
      throw new ConflictException(
        'This invite code has already been used and cannot be revoked',
      );
    }
    return { revoked: true };
  }

  private inviteStatus(
    invite: { usedAt: Date | null; expiresAt: Date },
    now: Date,
  ): InviteStatus {
    if (invite.usedAt) return 'used';
    return invite.expiresAt > now ? 'active' : 'expired';
  }

  async list(ownerId: string, status?: TenancyStatus, q?: string) {
    return this.prisma.tenancy.findMany({
      where: {
        room: { house: { ownerId } },
        ...(status ? { status } : {}),
        // Tenant-name search (case-insensitive substring), additive to the
        // status filter — powers the owner's "find my tenant" box.
        ...(q ? { tenantName: { contains: q, mode: 'insensitive' } } : {}),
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
    const { invites, user, ...rest } = tenancy;
    // Gov-ID number + permanent address are scoped to the CURRENT tenancy:
    // once archived, the ex-landlord keeps name/contact for ledger labeling
    // but loses the sensitive identity fields.
    const scopedUser =
      user && tenancy.status !== TenancyStatus.ACTIVE
        ? { ...user, permanentAddress: null, idNumber: null }
        : user;
    return { ...rest, user: scopedUser, activeInvite: invites[0] ?? null };
  }

  async update(ownerId: string, tenancyId: string, dto: UpdateTenancyDto) {
    const tenancy = await this.assertOwned(ownerId, tenancyId);
    if (tenancy.status === TenancyStatus.ARCHIVED) {
      throw new ConflictException('Archived tenancies cannot be edited');
    }
    await this.subscription.assertRoomUnlocked(tenancy.roomId);
    // A rent change is a money-path action: its audit row commits atomically
    // with the update (same-name edits and no-op amounts write no audit).
    const newRent =
      dto.monthlyRent !== undefined
        ? new Prisma.Decimal(dto.monthlyRent)
        : undefined;
    const rentChanged =
      newRent !== undefined && !newRent.equals(tenancy.monthlyRent);
    return this.prisma.$transaction(async (tx) => {
      const updated = await tx.tenancy.update({
        where: { id: tenancyId },
        data: {
          tenantName: dto.tenantName,
          dueDay: dto.dueDay,
          monthlyRent: newRent,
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
      if (rentChanged) {
        await appendAudit(tx, {
          actorId: ownerId,
          action: OwnerAuditAction.UPDATE_RENT,
          targetType: 'Tenancy',
          targetId: tenancyId,
          metadata: {
            from: tenancy.monthlyRent.toString(),
            to: newRent.toString(),
          },
        });
      }
      return updated;
    });
  }

  /**
   * Move-out: frees the room slot, keeps all history. Ghost-bill cleanup:
   * RENT/GUEST bills already generated (the cron runs up to 7 days ahead) for
   * periods due AFTER the move-out date are voided — unless they carry
   * accepted money. Past-due debt is untouched: they still owe it.
   */
  async archive(ownerId: string, tenancyId: string, dto: ArchiveTenancyDto) {
    const tenancy = await this.assertOwned(ownerId, tenancyId);
    if (tenancy.status === TenancyStatus.ARCHIVED) {
      throw new ConflictException('Tenancy is already archived');
    }
    const moveOut = dto.moveOut ? new Date(dto.moveOut) : new Date();
    const archived = await this.prisma.$transaction(async (tx) => {
      await tx.inviteCode.deleteMany({
        where: { tenancyId, usedAt: null },
      });
      const updated = await tx.tenancy.update({
        where: { id: tenancyId },
        data: {
          status: TenancyStatus.ARCHIVED,
          moveOut,
          moveOutNote: dto.moveOutNote,
        },
      });
      // Move-out is a money-path action (frees the slot, voids future bills):
      // audited atomically with the archive itself.
      await appendAudit(tx, {
        actorId: ownerId,
        action: OwnerAuditAction.ARCHIVE_TENANCY,
        targetType: 'Tenancy',
        targetId: tenancyId,
        metadata: {
          moveOut: moveOut.toISOString(),
          ...(dto.moveOutNote ? { moveOutNote: dto.moveOutNote } : {}),
        },
      });
      return updated;
    });
    await this.voidBillsAfterMoveOut(ownerId, tenancyId, moveOut);
    return archived;
  }

  /**
   * Voids the tenancy's future-period RENT/GUEST bills (due after `moveOut`)
   * that have no accepted payments, via the regular voidBill machinery so any
   * pending submissions are auto-rejected and the tenant is notified.
   */
  private async voidBillsAfterMoveOut(
    ownerId: string,
    tenancyId: string,
    moveOut: Date,
  ) {
    const ghosts = await this.prisma.bill.findMany({
      where: {
        tenancyId,
        voidedAt: null,
        type: { in: [BillType.RENT, BillType.GUEST] },
        dueDate: { gt: moveOut },
        payments: { none: { status: PaymentStatus.ACCEPTED } },
      },
      select: { id: true },
    });
    for (const ghost of ghosts) {
      try {
        await this.bills.voidBill(ownerId, ghost.id, {
          reason: 'Tenancy archived',
        });
      } catch (e) {
        // Lost a race with a concurrent void — the bill is gone either way.
        if (!(e instanceof ConflictException)) throw e;
      }
    }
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
            // Same occupant definition as create-tenancy: guests take a slot.
            tenancies: OCCUPANT_TENANCIES,
          },
        },
      },
    });
    if (!tenancy) {
      throw new NotFoundException('No active tenancy for this account');
    }

    const { room, ...rest } = tenancy;
    const { tenancies: occupying, house, ...roomRest } = room;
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
        occupied: occupantsFromTenancies(occupying),
      },
      branding,
    };
  }

  private async assertOwned(ownerId: string, tenancyId: string) {
    const tenancy = await this.prisma.tenancy.findFirst({
      where: { id: tenancyId, room: { house: { ownerId } } },
      // Carried so invite issuance can 409 on an archived parent house.
      include: { room: { select: { house: { select: { archivedAt: true } } } } },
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

  /**
   * Invite lifetime in hours: INVITE_CODE_TTL_HOURS when set to a positive
   * integer, otherwise the historical 7-day default. Boot validation rejects
   * bad values, but this stays defensive so a bypassed/partial env can never
   * produce an already-expired or never-expiring code.
   */
  private inviteTtlHours(): number {
    const raw = this.config.get<string | number>('INVITE_CODE_TTL_HOURS');
    if (raw === undefined || raw === null || raw === '') {
      return DEFAULT_INVITE_TTL_HOURS;
    }
    const hours = Number(raw);
    if (!Number.isInteger(hours) || hours <= 0) {
      return DEFAULT_INVITE_TTL_HOURS;
    }
    return hours;
  }

  private inviteExpiry(): Date {
    return new Date(Date.now() + this.inviteTtlHours() * 60 * 60 * 1000);
  }
}
