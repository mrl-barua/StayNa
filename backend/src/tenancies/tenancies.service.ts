import {
  ConflictException,
  Injectable,
  NotFoundException,
} from '@nestjs/common';
import { ConfigService } from '@nestjs/config';
import {
  Bill,
  BillType,
  PaymentStatus,
  Prisma,
  TenancyStatus,
} from '@prisma/client';
import { randomInt } from 'crypto';
import { BillsService } from '../bills/bills.service';
import { manilaToday } from '../bills/manila-date';
import { BrandingService } from '../branding/branding.service';
import { NotificationType } from '../notifications/notification-types';
import { NotificationsService } from '../notifications/notifications.service';
import { PrismaService } from '../prisma/prisma.service';
import { RoomsService } from '../rooms/rooms.service';
import { SubscriptionService } from '../subscription/subscription.service';
import {
  ArchiveTenancyDto,
  CreateTenancyDto,
  ListInvitesQueryDto,
  ListTenanciesQueryDto,
  TransferTenancyDto,
  UpdateTenancyDto,
} from './dto/tenancies.dto';
import type { InviteStatus } from './dto/tenancies.dto';
import { appendAudit, OwnerAuditAction } from '../common/audit';
import { clampPageSize, toCursorPage } from '../common/pagination';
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

const ZERO = new Prisma.Decimal(0);

const DAY_MS = 24 * 60 * 60 * 1000;

/** Month labels for bill descriptions — matches the rent cron's wording. */
const MONTHS = [
  'January',
  'February',
  'March',
  'April',
  'May',
  'June',
  'July',
  'August',
  'September',
  'October',
  'November',
  'December',
];

/**
 * Sentinel proofPath for payments created by the move-out settlement (deposit/
 * advance applied to outstanding bills). Real proofs are always stored under
 * "proofs/<uuid>.<ext>" (see uploads/storage.ts), so this value is
 * unambiguous: it never resolves to a file and clients use it to render a
 * "paid from held funds" row instead of a proof photo.
 */
export const DEPOSIT_SETTLEMENT_PROOF = 'deposit-settlement';

/** Per-bill application recorded in the ARCHIVE_TENANCY audit payload. */
interface SettlementApplication {
  billId: string;
  description: string;
  amount: string;
}

export interface SettlementSummary {
  depositApplied: string;
  advanceApplied: string;
  appliedTotal: string;
  /** Held money left over after covering every outstanding bill — owed back
   * to the tenant. Recorded only; no money movement is modeled. */
  refundDue: string;
  applications: SettlementApplication[];
}

@Injectable()
export class TenanciesService {
  constructor(
    private readonly prisma: PrismaService,
    private readonly roomsService: RoomsService,
    private readonly subscription: SubscriptionService,
    private readonly branding: BrandingService,
    private readonly bills: BillsService,
    private readonly notifications: NotificationsService,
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
            graceDays: dto.graceDays,
            acceptedMethods: dto.acceptedMethods,
            lateRules: dto.lateRules,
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

  /**
   * Tenancies across the owner's houses, newest first and cursor-paginated
   * (the payments envelope: `{ items, nextCursor }`). The `status` and `q`
   * filters stay additive inside the same owner-scoped where; `(createdAt
   * desc, id desc)` keeps the cursor stable when timestamps tie.
   */
  async list(ownerId: string, query: ListTenanciesQueryDto = {}) {
    const limit = clampPageSize(query.limit);
    const rows = await this.prisma.tenancy.findMany({
      where: {
        room: { house: { ownerId } },
        ...(query.status ? { status: query.status } : {}),
        // Tenant-name search (case-insensitive substring), additive to the
        // status filter — powers the owner's "find my tenant" box.
        ...(query.q
          ? { tenantName: { contains: query.q, mode: 'insensitive' } }
          : {}),
      },
      orderBy: [{ createdAt: 'desc' }, { id: 'desc' }],
      // Over-fetch one row to detect whether a further page exists.
      take: limit + 1,
      ...(query.cursor ? { cursor: { id: query.cursor }, skip: 1 } : {}),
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
    return toCursorPage(rows, limit);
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
          graceDays: dto.graceDays,
          acceptedMethods: dto.acceptedMethods,
          lateRules: dto.lateRules,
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
   * IMPROVEMENTS §7 — move a tenant to another room with a clean ledger split.
   *
   * Billing treatment for the period containing `effectiveDate` (the Manila
   * calendar month, keyed exactly like the rent cron):
   * - live RENT bill with NO accepted money → voided ("Room transfer") and
   *   replaced by a close-out prorated bill for the old room (period start →
   *   day before the transfer, at the old rent) plus a prorated bill for the
   *   new room (transfer day → period end, at the new rent). Daily rate =
   *   monthlyRent / days in the month.
   * - RENT bill carrying accepted money → left untouched (paid history is
   *   never rewritten). If the rent went UP, a prorated EXTRA adjustment bill
   *   covers the difference; if it went DOWN nothing is issued and the
   *   response notes the amount to settle manually.
   * - no bill row at all (the cron only generates within its 7-day lead) →
   *   the prorated split is issued directly; the first replacement bill
   *   carries the cron's period key so the (tenancy, type, period) pre-check
   *   — which deliberately ignores voidedAt (waive semantics) — never
   *   generates a duplicate full-month bill. Only ONE live bill ever carries
   *   the key, so the partial unique index holds.
   * - a previously VOIDED bill for the period (= waived) → the waiver is
   *   respected: no replacement bills are issued.
   * - already-generated LATER periods (the cron's lead window) when the rent
   *   changed → voided and reissued at the new rent for the full period,
   *   unless they carry accepted money (left alone and noted). Periods after
   *   that bill at the new rent automatically — the cron reads the tenancy.
   *
   * Everything (capacity check included) commits in ONE serializable
   * transaction with the standard P2034 retry; the tenant is notified after
   * commit. Guest bills are untouched: guests move with the tenancy and their
   * fee snapshot does not depend on the room.
   */
  async transfer(ownerId: string, tenancyId: string, dto: TransferTenancyDto) {
    const tenancy = await this.prisma.tenancy.findFirst({
      where: { id: tenancyId, room: { house: { ownerId } } },
      include: { room: { select: { id: true, name: true } } },
    });
    if (!tenancy) throw new NotFoundException('Tenancy not found');
    if (tenancy.status !== TenancyStatus.ACTIVE) {
      throw new ConflictException('Only active tenancies can be transferred');
    }
    if (dto.roomId === tenancy.roomId) {
      throw new ConflictException('The tenant is already in this room');
    }
    // IDOR-safe both ways: the tenancy (above) and the target room must both
    // resolve under the caller's houses. Cross-house is fine — same owner.
    const targetRoom = await this.prisma.room.findFirst({
      where: { id: dto.roomId, house: { ownerId } },
      include: { house: { select: { archivedAt: true } } },
    });
    if (!targetRoom) throw new NotFoundException('Room not found');
    if (targetRoom.archivedAt) {
      throw new ConflictException('Cannot transfer into an archived room');
    }
    if (targetRoom.house.archivedAt) {
      throw new ConflictException(
        'Cannot transfer into a room under an archived house',
      );
    }
    await this.subscription.assertRoomUnlocked(targetRoom.id);

    // DTO guarantees a plain YYYY-MM-DD → UTC midnight, matching @db.Date.
    const effective = new Date(dto.effectiveDate);
    const today = manilaToday();
    const currentPeriodStart = new Date(
      Date.UTC(today.getUTCFullYear(), today.getUTCMonth(), 1),
    );
    if (effective < currentPeriodStart) {
      throw new ConflictException(
        'The effective date falls before the current billing period — settled history is never rewritten',
      );
    }
    // At most one period ahead: the tenancy's room/rent flip immediately, so
    // periods between "now" and a far-future effective date would bill wrong.
    const nextPeriodEnd = new Date(
      Date.UTC(today.getUTCFullYear(), today.getUTCMonth() + 2, 0),
    );
    if (effective > nextPeriodEnd) {
      throw new ConflictException(
        'Transfers can be scheduled at most one billing period ahead',
      );
    }
    if (effective < tenancy.moveIn) {
      throw new ConflictException(
        'The effective date falls before the move-in date',
      );
    }

    const oldRent = tenancy.monthlyRent;
    const newRent =
      dto.newRent !== undefined ? new Prisma.Decimal(dto.newRent) : oldRent;

    // SERIALIZABLE so a concurrent create/transfer can't overfill the target
    // room, and so the ledger rewrite commits as one unit.
    const summary = await runSerializable(
      this.prisma,
      async (tx) => {
        const occupants = await countRoomOccupants(tx, targetRoom.id);
        if (occupants >= targetRoom.capacity) {
          throw new ConflictException(
            `Room is full (${occupants}/${targetRoom.capacity} slots taken)`,
          );
        }
        return this.applyTransferLedger(tx, {
          ownerId,
          tenancy,
          fromRoomName: tenancy.room.name,
          targetRoom: { id: targetRoom.id, name: targetRoom.name },
          effective,
          effectiveDateRaw: dto.effectiveDate,
          today,
          oldRent,
          newRent,
        });
      },
      'Another update filled this room at the same time — please try again.',
    );

    if (tenancy.userId) {
      await this.notifications.create({
        userId: tenancy.userId,
        type: NotificationType.TENANCY_TRANSFERRED,
        title: 'Room transfer',
        body:
          `You are being moved from ${tenancy.room.name} to ` +
          `${targetRoom.name} effective ${dto.effectiveDate}. ` +
          'Your rent bills were adjusted accordingly.',
        payload: { tenancyId, roomId: targetRoom.id },
      });
    }
    return summary;
  }

  /** The in-transaction ledger work for {@link transfer}. */
  private async applyTransferLedger(
    tx: Prisma.TransactionClient,
    input: {
      ownerId: string;
      tenancy: {
        id: string;
        roomId: string;
        dueDay: number;
        moveIn: Date;
        userId: string | null;
      };
      fromRoomName: string;
      targetRoom: { id: string; name: string };
      effective: Date;
      /** The DTO's plain YYYY-MM-DD, used verbatim in labels/audit. */
      effectiveDateRaw: string;
      today: Date;
      oldRent: Prisma.Decimal;
      newRent: Prisma.Decimal;
    },
  ) {
    const { ownerId, tenancy, targetRoom, effective, today, oldRent, newRent } =
      input;
    const notes: string[] = [];
    const voidedBills: { id: string; description: string }[] = [];
    const createdBills: Bill[] = [];

    // Period math — the Manila calendar month containing the effective date,
    // keyed exactly like the rent cron ("YYYY-MM").
    const year = effective.getUTCFullYear();
    const month = effective.getUTCMonth();
    const period = `${year}-${String(month + 1).padStart(2, '0')}`;
    const label = `${MONTHS[month]} ${year}`;
    const daysInPeriod = new Date(Date.UTC(year, month + 1, 0)).getUTCDate();
    const closeOutDays = effective.getUTCDate() - 1; // start → day before move
    const remainingDays = daysInPeriod - closeOutDays;
    const periodDueDate = new Date(Date.UTC(year, month, tenancy.dueDay));
    const iso = (date: Date) => date.toISOString().slice(0, 10);
    const prorate = (rent: Prisma.Decimal, days: number) =>
      rent.mul(days).div(daysInPeriod).toDecimalPlaces(2);

    /**
     * Issues the prorated split for the effective period. Exactly ONE of the
     * created bills carries the cron's period key: the pre-check in
     * createBillIfAbsent then finds a row and never generates a duplicate
     * full-month bill, while the partial unique index (one LIVE non-template
     * bill per tenancy/type/period) is never violated.
     */
    const createReplacementPair = async () => {
      let keyCarried = false;
      const carryPeriodKey = () => {
        if (keyCarried) return null;
        keyCarried = true;
        return period;
      };
      if (closeOutDays > 0) {
        const dayBefore = new Date(effective.getTime() - DAY_MS);
        createdBills.push(
          await tx.bill.create({
            data: {
              tenancyId: tenancy.id,
              type: BillType.RENT,
              description:
                `Rent for ${label} — ${input.fromRoomName} until ` +
                `${iso(dayBefore)} (room transfer close-out)`,
              amount: prorate(oldRent, closeOutDays),
              dueDate: periodDueDate,
              period: carryPeriodKey(),
            },
          }),
        );
      }
      createdBills.push(
        await tx.bill.create({
          data: {
            tenancyId: tenancy.id,
            type: BillType.RENT,
            description:
              closeOutDays > 0
                ? `Rent for ${label} — ${targetRoom.name} from ` +
                  `${input.effectiveDateRaw} (room transfer, prorated)`
                : `Rent for ${label} — ${targetRoom.name} (room transfer)`,
            amount:
              closeOutDays > 0 ? prorate(newRent, remainingDays) : newRent,
            dueDate: periodDueDate,
            period: carryPeriodKey(),
          },
        }),
      );
    };

    const liveBill = await tx.bill.findFirst({
      where: {
        tenancyId: tenancy.id,
        type: BillType.RENT,
        period,
        voidedAt: null,
        templateId: null,
      },
      include: {
        payments: {
          where: { status: PaymentStatus.ACCEPTED },
          select: { id: true },
          take: 1,
        },
      },
    });

    if (liveBill) {
      if (liveBill.payments.length === 0) {
        // Clean swap: void and reissue prorated in the SAME transaction (this
        // is a correction, not a waive). Pending submissions are auto-rejected
        // and notified by the regular void machinery.
        await this.bills.voidBill(
          ownerId,
          liveBill.id,
          { reason: 'Room transfer' },
          tx,
        );
        voidedBills.push({
          id: liveBill.id,
          description: liveBill.description,
        });
        await createReplacementPair();
      } else if (newRent.gt(oldRent)) {
        // Accepted money on the bill: paid history stays untouched; the rent
        // increase is billed as a prorated one-off adjustment instead.
        const adjustment = prorate(newRent.sub(oldRent), remainingDays);
        if (adjustment.gt(0)) {
          createdBills.push(
            await tx.bill.create({
              data: {
                tenancyId: tenancy.id,
                type: BillType.EXTRA,
                description:
                  `Rent adjustment for ${label} — room transfer to ` +
                  `${targetRoom.name} from ${input.effectiveDateRaw}`,
                amount: adjustment,
                // Never due before the move itself.
                dueDate: periodDueDate >= effective ? periodDueDate : effective,
              },
            }),
          );
          notes.push(
            `The ${label} rent bill already carries accepted payments and ` +
              `was left untouched; a prorated ₱${adjustment.toFixed(2)} ` +
              'adjustment bill was issued instead.',
          );
        }
      } else if (newRent.lt(oldRent)) {
        const overpaid = prorate(oldRent.sub(newRent), remainingDays);
        notes.push(
          `The ${label} rent bill already carries accepted payments and was ` +
            'left untouched. The new rent is lower — no adjustment was ' +
            `issued; settle the ₱${overpaid.toFixed(2)} difference manually ` +
            'if needed.',
        );
      } else {
        notes.push(
          `The ${label} rent bill already carries accepted payments and was ` +
            'left untouched (rent unchanged).',
        );
      }
    } else {
      const anyRow = await tx.bill.findFirst({
        where: {
          tenancyId: tenancy.id,
          type: BillType.RENT,
          period,
          templateId: null,
        },
        select: { id: true },
      });
      if (anyRow) {
        // Voided = waived (rent-cron semantics): the owner chose not to bill
        // this period, and a transfer must not resurrect it.
        notes.push(
          `The ${label} rent bill was previously voided (waived) — no ` +
            'prorated bills were issued for it.',
        );
      } else {
        // Not generated yet (the cron only runs within its 7-day lead).
        await createReplacementPair();
      }
    }

    if (!newRent.equals(oldRent)) {
      // The cron generates up to 7 days ahead: a LATER period may already
      // carry a full-month bill at the old rent. Reissue at the new rent
      // unless money already landed on it.
      const futureBills = await tx.bill.findMany({
        where: {
          tenancyId: tenancy.id,
          type: BillType.RENT,
          voidedAt: null,
          templateId: null,
          period: { gt: period },
        },
        include: {
          payments: {
            where: { status: PaymentStatus.ACCEPTED },
            select: { id: true },
            take: 1,
          },
        },
      });
      for (const future of futureBills) {
        if (future.payments.length > 0) {
          notes.push(
            `"${future.description}" already carries accepted payments and ` +
              'was left at the old amount.',
          );
          continue;
        }
        await this.bills.voidBill(
          ownerId,
          future.id,
          { reason: 'Room transfer — reissued at the new rent' },
          tx,
        );
        voidedBills.push({ id: future.id, description: future.description });
        createdBills.push(
          await tx.bill.create({
            data: {
              tenancyId: tenancy.id,
              type: BillType.RENT,
              description: future.description,
              amount: newRent,
              dueDate: future.dueDate,
              // The voided row frees the key (the partial unique index only
              // covers live rows), so the reissue reclaims it and the cron's
              // pre-check keeps skipping the period.
              period: future.period,
            },
          }),
        );
      }

      // A transfer scheduled one period ahead flips the tenancy's rent NOW,
      // but the CURRENT period may not be billed yet (the cron only generates
      // within its lead window) and must still bill at the OLD rent for the
      // old room. Pre-issue it so the cron never bills it at the new rent.
      const todayPeriod = `${today.getUTCFullYear()}-${String(today.getUTCMonth() + 1).padStart(2, '0')}`;
      if (period > todayPeriod) {
        const currentDueDate = new Date(
          Date.UTC(today.getUTCFullYear(), today.getUTCMonth(), tenancy.dueDay),
        );
        const currentRow = await tx.bill.findFirst({
          where: {
            tenancyId: tenancy.id,
            type: BillType.RENT,
            period: todayPeriod,
            templateId: null,
          },
          select: { id: true },
        });
        if (!currentRow && currentDueDate >= tenancy.moveIn) {
          createdBills.push(
            await tx.bill.create({
              data: {
                tenancyId: tenancy.id,
                type: BillType.RENT,
                description: `Rent for ${MONTHS[today.getUTCMonth()]} ${today.getUTCFullYear()}`,
                amount: oldRent,
                dueDate: currentDueDate,
                period: todayPeriod,
              },
            }),
          );
          notes.push(
            'The current period was billed at the old rent ahead of the ' +
              'scheduled transfer.',
          );
        }
      }
    }

    const updatedTenancy = await tx.tenancy.update({
      where: { id: tenancy.id },
      data: { roomId: targetRoom.id, monthlyRent: newRent },
    });
    const transfer = await tx.roomTransfer.create({
      data: {
        tenancyId: tenancy.id,
        fromRoomId: tenancy.roomId,
        toRoomId: targetRoom.id,
        effectiveDate: effective,
        oldRent,
        newRent,
      },
    });
    // Money-path action: the audit row commits atomically with the move.
    await appendAudit(tx, {
      actorId: ownerId,
      action: OwnerAuditAction.TRANSFER_TENANCY,
      targetType: 'Tenancy',
      targetId: tenancy.id,
      metadata: {
        fromRoomId: tenancy.roomId,
        toRoomId: targetRoom.id,
        effectiveDate: input.effectiveDateRaw,
        rentFrom: oldRent.toString(),
        rentTo: newRent.toString(),
        voidedBillIds: voidedBills.map((bill) => bill.id),
        createdBillIds: createdBills.map((bill) => bill.id),
      },
    });

    return {
      transfer,
      tenancy: updatedTenancy,
      fromRoom: { id: tenancy.roomId, name: input.fromRoomName },
      toRoom: { id: targetRoom.id, name: targetRoom.name },
      voidedBills,
      createdBills,
      notes,
    };
  }

  /**
   * Move-out: frees the room slot, keeps all history. Ghost-bill cleanup:
   * RENT/GUEST bills already generated (the cron runs up to 7 days ahead) for
   * periods due AFTER the move-out date are voided — unless they carry
   * accepted money. Past-due debt is untouched: they still owe it.
   *
   * Optional settlement (applyDeposit/applyAdvance): the held deposit and/or
   * advance is consumed against outstanding bills oldest-first, recorded as
   * ACCEPTED PaymentSubmission rows (proofPath = DEPOSIT_SETTLEMENT_PROOF) so
   * the derived bill status and the SOA stay consistent with every other
   * accepted payment. The unapplied remainder is refund-due: recorded in the
   * audit payload and returned to the caller, never modeled as money movement.
   * Everything commits atomically with the archive itself.
   */
  async archive(ownerId: string, tenancyId: string, dto: ArchiveTenancyDto) {
    const tenancy = await this.assertOwned(ownerId, tenancyId);
    if (tenancy.status === TenancyStatus.ARCHIVED) {
      throw new ConflictException('Tenancy is already archived');
    }
    const applyDeposit = dto.applyDeposit === true;
    const applyAdvance = dto.applyAdvance === true;
    if (applyDeposit || applyAdvance) {
      const pool = (applyDeposit ? tenancy.depositHeld : ZERO).add(
        applyAdvance ? tenancy.advanceHeld : ZERO,
      );
      if (pool.lte(0)) {
        throw new ConflictException(
          'Nothing to apply: this tenancy holds no deposit or advance',
        );
      }
    }
    const moveOut = dto.moveOut ? new Date(dto.moveOut) : new Date();
    const archived = await this.prisma.$transaction(async (tx) => {
      await tx.inviteCode.deleteMany({
        where: { tenancyId, usedAt: null },
      });
      // Settle BEFORE flipping the status so the payments land while the
      // outstanding-bill snapshot is read in the same transaction.
      const settlement =
        applyDeposit || applyAdvance
          ? await this.settleHeldFunds(tx, tenancy, {
              applyDeposit,
              applyAdvance,
              moveOut,
            })
          : null;
      const updated = await tx.tenancy.update({
        where: { id: tenancyId },
        data: {
          status: TenancyStatus.ARCHIVED,
          moveOut,
          moveOutNote: dto.moveOutNote,
          // Consumed funds leave the "held" state: applied to bills or
          // refund-due — either way no longer held by the owner.
          ...(applyDeposit ? { depositHeld: ZERO } : {}),
          ...(applyAdvance ? { advanceHeld: ZERO } : {}),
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
          ...(settlement
            ? { settlement: settlement as unknown as Prisma.InputJsonValue }
            : {}),
        },
      });
      return settlement ? { ...updated, settlement } : updated;
    });
    await this.voidBillsAfterMoveOut(ownerId, tenancyId, moveOut);
    return archived;
  }

  /**
   * Consume the held deposit (first) and/or advance against the tenancy's
   * outstanding bills, oldest due date first, inside the archive transaction.
   * Each application is an ACCEPTED PaymentSubmission — the same ledger rows
   * an owner-accepted payment writes — capped at the bill's remaining balance
   * (never over-applied) and at the remaining pool, all in Decimal arithmetic.
   *
   * Bills the archive is ABOUT to void (future-period RENT/GUEST with no
   * accepted money — the exact ghost query in voidBillsAfterMoveOut) are
   * excluded: applying held money to them would both waste the deposit and
   * shield them from the void.
   */
  private async settleHeldFunds(
    tx: Prisma.TransactionClient,
    tenancy: { id: string; depositHeld: Prisma.Decimal; advanceHeld: Prisma.Decimal },
    opts: { applyDeposit: boolean; applyAdvance: boolean; moveOut: Date },
  ): Promise<SettlementSummary> {
    const depositPool = opts.applyDeposit ? tenancy.depositHeld : ZERO;
    const advancePool = opts.applyAdvance ? tenancy.advanceHeld : ZERO;
    const pool = depositPool.add(advancePool);

    const bills = await tx.bill.findMany({
      where: {
        tenancyId: tenancy.id,
        voidedAt: null,
        // NOT(ghost): skip the bills voidBillsAfterMoveOut will void anyway.
        NOT: {
          type: { in: [BillType.RENT, BillType.GUEST] },
          dueDate: { gt: opts.moveOut },
          payments: { none: { status: PaymentStatus.ACCEPTED } },
        },
      },
      orderBy: { dueDate: 'asc' },
      include: {
        payments: { select: { amount: true, status: true } },
      },
    });

    const now = new Date();
    const applications: SettlementApplication[] = [];
    let remaining = pool;
    for (const bill of bills) {
      if (remaining.lte(0)) break;
      const accepted = bill.payments
        .filter((p) => p.status === PaymentStatus.ACCEPTED)
        .reduce((sum, p) => sum.add(p.amount), ZERO);
      const outstanding = bill.amount.sub(accepted);
      if (outstanding.lte(0)) continue;
      const applied = outstanding.lte(remaining) ? outstanding : remaining;
      await tx.paymentSubmission.create({
        data: {
          billId: bill.id,
          amount: applied,
          proofPath: DEPOSIT_SETTLEMENT_PROOF,
          status: PaymentStatus.ACCEPTED,
          decidedAt: now,
        },
      });
      applications.push({
        billId: bill.id,
        description: bill.description,
        amount: applied.toFixed(2),
      });
      remaining = remaining.sub(applied);
    }

    const appliedTotal = pool.sub(remaining);
    // Deposit is consumed before advance — pure reporting split.
    const depositApplied = appliedTotal.lte(depositPool)
      ? appliedTotal
      : depositPool;
    return {
      depositApplied: depositApplied.toFixed(2),
      advanceApplied: appliedTotal.sub(depositApplied).toFixed(2),
      appliedTotal: appliedTotal.toFixed(2),
      refundDue: remaining.toFixed(2),
      applications,
    };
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
