import {
  BadRequestException,
  ConflictException,
  Injectable,
  NotFoundException,
} from '@nestjs/common';
import {
  OrderStatus,
  PaymentStatus,
  Prisma,
  Role,
  TenancyStatus,
  Tier,
  UpgradeRequestStatus,
} from '@prisma/client';
import * as bcrypt from 'bcrypt';
import { withDerivedStatus } from '../bills/bill-status';
import { manilaToday } from '../bills/manila-date';
import type { AuthUser } from '../common/decorators/current-user.decorator';
import { clampPageSize, toCursorPage } from '../common/pagination';
import { PrismaService } from '../prisma/prisma.service';
import { StatementsService } from '../statements/statements.service';
import { SubscriptionService } from '../subscription/subscription.service';
import { isOverCap, tierCaps } from '../subscription/tier-config';
import { tierRank } from '../subscription/tier-sizing';
import {
  CreateAdminDto,
  CreateOwnerDto,
  ListAuditLogsQueryDto,
  ListOwnerOrdersQueryDto,
  ListOwnersQueryDto,
  ListWaitlistQueryDto,
  OwnerSortField,
  OwnerStatusFilter,
  SetSubscriptionDto,
  SortOrder,
  UpdateOwnerDto,
  WaitlistStatusFilter,
} from './dto/admin.dto';
import { generateTempPassword } from './password.util';

const OWNER_SELECT = {
  id: true,
  name: true,
  email: true,
  phone: true,
  active: true,
  tier: true,
  tierPaidThru: true,
  subscriptionCancelledAt: true,
  createdAt: true,
  _count: { select: { houses: true } },
} as const;

/** Admin-management list/detail row (development-only self-service). */
const ADMIN_SELECT = {
  id: true,
  name: true,
  email: true,
  active: true,
  mustChangePassword: true,
  createdAt: true,
} as const;

/** Owner summary on each upgrade request, so the admin sees who's asking. */
const UPGRADE_REQUEST_INCLUDE = {
  owner: { select: { id: true, name: true, email: true, tier: true } },
} as const;

/**
 * Audit action names — kept as constants so reads and writes never drift.
 * `AuditLog.action` is a plain string column (not a Prisma enum), so adding an
 * action here needs no migration.
 */
export const AuditAction = {
  CREATE_OWNER: 'CREATE_OWNER',
  UPDATE_OWNER: 'UPDATE_OWNER',
  SET_TIER: 'SET_TIER',
  SET_ACTIVE: 'SET_ACTIVE',
  RESET_PASSWORD: 'RESET_PASSWORD',
  HANDLE_UPGRADE_REQUEST: 'HANDLE_UPGRADE_REQUEST',
  HANDLE_WAITLIST_LEAD: 'HANDLE_WAITLIST_LEAD',
  VOID_INVITE_CODE: 'VOID_INVITE_CODE',
  CREATE_ADMIN: 'CREATE_ADMIN',
  DEACTIVATE_ADMIN: 'DEACTIVATE_ADMIN',
  ACTIVATE_ADMIN: 'ACTIVATE_ADMIN',
  RESET_ADMIN_PASSWORD: 'RESET_ADMIN_PASSWORD',
  LOCK_OVER_CAP: 'LOCK_OVER_CAP',
  LOCK_HOUSE: 'LOCK_HOUSE',
  UNLOCK_HOUSE: 'UNLOCK_HOUSE',
  LOCK_ROOM: 'LOCK_ROOM',
  UNLOCK_ROOM: 'UNLOCK_ROOM',
} as const;

/**
 * Support-facing status of an invite code, derived (never stored): USED once
 * consumed by a registration, EXPIRED past `expiresAt` (voiding sets
 * `expiresAt` to now, so a voided code reads EXPIRED), ACTIVE otherwise.
 */
export type InviteCodeStatus = 'ACTIVE' | 'USED' | 'EXPIRED';

/** Tenancy/house/owner context shown alongside an invite-code lookup. */
const INVITE_CODE_TENANCY_SELECT = {
  id: true,
  tenantName: true,
  status: true,
  room: {
    select: {
      id: true,
      name: true,
      house: {
        select: {
          id: true,
          name: true,
          owner: { select: { id: true, name: true, email: true } },
        },
      },
    },
  },
} as const;

const ZERO = new Prisma.Decimal(0);
const sum = (xs: Prisma.Decimal[]) => xs.reduce((a, b) => a.plus(b), ZERO);

@Injectable()
export class AdminService {
  constructor(
    private readonly prisma: PrismaService,
    private readonly statements: StatementsService,
    private readonly subscription: SubscriptionService,
  ) {}

  /**
   * Append one row to the admin audit trail. Best-effort and never part of the
   * action's own transaction — an audit failure must not fail the action it
   * records. `actorId` is the acting admin's User id.
   */
  private async recordAudit(
    actorId: string,
    action: string,
    targetType: string,
    targetId?: string | null,
    metadata?: Prisma.InputJsonValue,
  ): Promise<void> {
    await this.prisma.auditLog
      .create({
        data: {
          actorId,
          action,
          targetType,
          targetId: targetId ?? null,
          metadata,
        },
      })
      .catch(() => undefined);
  }

  /**
   * Create an owner with a generated temporary password. The plaintext is
   * returned ONCE (only here) for the admin to hand over; only the hash is
   * stored.
   */
  async createOwner(dto: CreateOwnerDto, actorId: string) {
    const email = dto.email.toLowerCase();
    const existing = await this.prisma.user.findUnique({ where: { email } });
    if (existing) throw new ConflictException('Email is already registered');

    const temporaryPassword = generateTempPassword();
    const owner = await this.prisma.user.create({
      data: {
        role: Role.OWNER,
        email,
        name: dto.name,
        phone: dto.phone,
        passwordHash: await bcrypt.hash(temporaryPassword, 10),
        // Admin-issued temp password: the owner must rotate it on first login
        // (cleared by POST /auth/change-password).
        mustChangePassword: true,
      },
      select: OWNER_SELECT,
    });
    await this.recordAudit(
      actorId,
      AuditAction.CREATE_OWNER,
      'User',
      owner.id,
      {
        email,
      },
    );
    return { owner, temporaryPassword };
  }

  /**
   * Owners with their boarding-house count. Optional case-insensitive search
   * over name/email, `status` (ACTIVE/SUSPENDED ⇔ `User.active`) and `tier`
   * filters, sortable by name/tier/createdAt (default: createdAt desc, i.e.
   * newest first), plus page/limit pagination (1-based; defaults page 1,
   * limit 20). Returns the page plus the total count so the UI can render
   * pagination.
   */
  async listOwners(query: ListOwnersQueryDto = {}) {
    const page = query.page ?? 1;
    const limit = query.limit ?? 20;
    const search = query.search?.trim();
    const where: Prisma.UserWhereInput = {
      role: Role.OWNER,
      ...(query.status
        ? { active: query.status === OwnerStatusFilter.ACTIVE }
        : {}),
      ...(query.tier ? { tier: query.tier } : {}),
      ...(search
        ? {
            OR: [
              { name: { contains: search, mode: 'insensitive' } },
              { email: { contains: search, mode: 'insensitive' } },
            ],
          }
        : {}),
    };
    const sort = query.sort ?? OwnerSortField.createdAt;
    const order = query.order ?? SortOrder.desc;
    // Non-unique sort keys (name, tier) get a createdAt tiebreak so pages
    // stay stable while the admin walks through them.
    const orderBy: Prisma.UserOrderByWithRelationInput[] =
      sort === OwnerSortField.createdAt
        ? [{ createdAt: order }]
        : [{ [sort]: order }, { createdAt: 'desc' }];
    const [data, total] = await this.prisma.$transaction([
      this.prisma.user.findMany({
        where,
        orderBy,
        skip: (page - 1) * limit,
        take: limit,
        select: OWNER_SELECT,
      }),
      this.prisma.user.count({ where }),
    ]);
    return { data, total, page, limit };
  }

  /**
   * Edit an owner's profile fields (name/email/phone). `phone: null` clears
   * the stored phone; email is normalized to lower-case and a duplicate maps
   * to 409 (the unique index is the arbiter, so a concurrent create can't
   * slip past a pre-check). Returns the same row shape as the owners list.
   */
  async updateOwner(ownerId: string, dto: UpdateOwnerDto, actorId: string) {
    await this.requireOwner(ownerId);
    const email = dto.email?.toLowerCase();
    // Audit only what was actually sent (null = cleared), never absent fields.
    const changes: Record<string, string | null> = {};
    if (dto.name !== undefined) changes.name = dto.name;
    if (email !== undefined) changes.email = email;
    if (dto.phone !== undefined) changes.phone = dto.phone;
    try {
      const owner = await this.prisma.user.update({
        where: { id: ownerId },
        data: { name: dto.name, email, phone: dto.phone },
        select: OWNER_SELECT,
      });
      await this.recordAudit(
        actorId,
        AuditAction.UPDATE_OWNER,
        'User',
        ownerId,
        changes,
      );
      return owner;
    } catch (err) {
      if (
        err instanceof Prisma.PrismaClientKnownRequestError &&
        err.code === 'P2002'
      ) {
        throw new ConflictException('Email is already registered');
      }
      throw err;
    }
  }

  /** Re-roll an owner's password; returns the new plaintext once. */
  async resetPassword(ownerId: string, actorId: string) {
    const owner = await this.requireOwner(ownerId);
    const temporaryPassword = generateTempPassword();
    await this.prisma.user.update({
      where: { id: owner.id },
      data: {
        passwordHash: await bcrypt.hash(temporaryPassword, 10),
        // Same temp-password contract as createOwner: rotate on next login.
        mustChangePassword: true,
      },
    });
    // Invalidate existing sessions so the old password truly stops working.
    await this.prisma.refreshToken.deleteMany({ where: { userId: owner.id } });
    await this.recordAudit(
      actorId,
      AuditAction.RESET_PASSWORD,
      'User',
      owner.id,
    );
    return { ownerId: owner.id, temporaryPassword };
  }

  /** Suspend or re-enable an owner. Suspending also kills active sessions. */
  async setActive(ownerId: string, active: boolean, actorId: string) {
    await this.requireOwner(ownerId);
    const owner = await this.prisma.user.update({
      where: { id: ownerId },
      data: { active },
      select: OWNER_SELECT,
    });
    if (!active) {
      await this.prisma.refreshToken.deleteMany({ where: { userId: ownerId } });
    }
    await this.recordAudit(actorId, AuditAction.SET_ACTIVE, 'User', ownerId, {
      active,
    });
    return owner;
  }

  /**
   * List ADMIN-role accounts, oldest first. Each row carries `isSelf`
   * (compares against the acting admin's id) so the console can grey out
   * self-actions (deactivate/reset-password on your own row) without extra
   * identity plumbing on the client.
   */
  async listAdmins(actorId: string) {
    const admins = await this.prisma.user.findMany({
      where: { role: Role.ADMIN },
      orderBy: { createdAt: 'asc' },
      select: ADMIN_SELECT,
    });
    return admins.map((a) => ({ ...a, isSelf: a.id === actorId }));
  }

  /**
   * Create an admin account with a generated temporary password. The CLI
   * `create-admin` script remains the bootstrap path for the very first admin
   * (it runs before any admin session exists to call this endpoint); this is
   * for adding more admins afterwards. Same one-time-password contract as
   * createOwner: the plaintext is returned ONCE for the caller to hand over.
   */
  async createAdmin(dto: CreateAdminDto, actorId: string) {
    const email = dto.email.toLowerCase();
    const existing = await this.prisma.user.findUnique({ where: { email } });
    if (existing) throw new ConflictException('Email is already registered');

    const temporaryPassword = generateTempPassword();
    const admin = await this.prisma.user.create({
      data: {
        role: Role.ADMIN,
        email,
        name: dto.name,
        passwordHash: await bcrypt.hash(temporaryPassword, 10),
        // Admin-issued temp password: rotated on first login, same as owners.
        mustChangePassword: true,
      },
      select: ADMIN_SELECT,
    });
    await this.recordAudit(
      actorId,
      AuditAction.CREATE_ADMIN,
      'User',
      admin.id,
      { email },
    );
    return { admin: { ...admin, isSelf: false }, temporaryPassword };
  }

  /**
   * Suspend or re-enable another admin account. Self-target is rejected
   * (409) for both directions — acting on your own account from a live
   * session isn't meaningful, and self-service password changes have their
   * own dialog. Suspending also kills the target's active sessions, same as
   * owner suspend.
   */
  async setAdminActive(adminId: string, active: boolean, actorId: string) {
    if (adminId === actorId) {
      throw new ConflictException(
        `You cannot ${active ? 'activate' : 'deactivate'} your own account`,
      );
    }
    await this.requireAdmin(adminId);
    const admin = await this.prisma.user.update({
      where: { id: adminId },
      data: { active },
      select: ADMIN_SELECT,
    });
    if (!active) {
      await this.prisma.refreshToken.deleteMany({ where: { userId: adminId } });
    }
    await this.recordAudit(
      actorId,
      active ? AuditAction.ACTIVATE_ADMIN : AuditAction.DEACTIVATE_ADMIN,
      'User',
      adminId,
      { active },
    );
    return { ...admin, isSelf: false };
  }

  /**
   * Re-roll another admin's password; returns the new plaintext once.
   * Self-target is rejected (409) — resetting your own password goes through
   * the change-password dialog instead, which doesn't need a temp password
   * or a hand-over step.
   */
  async resetAdminPassword(adminId: string, actorId: string) {
    if (adminId === actorId) {
      throw new ConflictException(
        'Use the change-password option to update your own password',
      );
    }
    const admin = await this.requireAdmin(adminId);
    const temporaryPassword = generateTempPassword();
    await this.prisma.user.update({
      where: { id: admin.id },
      data: {
        passwordHash: await bcrypt.hash(temporaryPassword, 10),
        mustChangePassword: true,
      },
    });
    // Invalidate existing sessions, same as owner reset-password.
    await this.prisma.refreshToken.deleteMany({ where: { userId: admin.id } });
    await this.recordAudit(
      actorId,
      AuditAction.RESET_ADMIN_PASSWORD,
      'User',
      admin.id,
    );
    return { adminId: admin.id, temporaryPassword };
  }

  /**
   * Set an owner's paid tier and/or record the offline payment's paid-through
   * date. `tierPaidThru: null` clears it. When the new tier is a strict
   * downgrade from the owner's prior tier, vacant units over the new cap are
   * auto-locked (SubscriptionService.autoLockOverCap) — occupied ones are
   * left for the owner's choose-active flow, same as the auto-downgrade cron.
   */
  async setSubscription(
    ownerId: string,
    dto: SetSubscriptionDto,
    actorId: string,
  ) {
    if (dto.tier === undefined && dto.tierPaidThru === undefined) {
      throw new BadRequestException('Provide tier and/or tierPaidThru');
    }
    const existing = await this.requireOwner(ownerId);
    const owner = await this.prisma.user.update({
      where: { id: ownerId },
      data: {
        tier: dto.tier,
        tierPaidThru:
          dto.tierPaidThru === undefined
            ? undefined
            : dto.tierPaidThru === null
              ? null
              : new Date(dto.tierPaidThru),
      },
      select: OWNER_SELECT,
    });

    let lockSummary:
      | Awaited<ReturnType<SubscriptionService['autoLockOverCap']>>
      | undefined;
    if (
      dto.tier !== undefined &&
      tierRank(dto.tier) < tierRank(existing.tier)
    ) {
      lockSummary = await this.subscription.autoLockOverCap(ownerId);
    }

    await this.recordAudit(actorId, AuditAction.SET_TIER, 'User', ownerId, {
      tier: dto.tier ?? null,
      tierPaidThru: dto.tierPaidThru ?? null,
      ...(lockSummary ? { lockSummary } : {}),
    });
    return lockSummary ? { ...owner, lockSummary } : owner;
  }

  /**
   * Owners on a paid tier whose payment has lapsed (paid-through is null or
   * before today). FREE owners owe nothing, so they're never overdue. A flag
   * for the admin — there is no auto-downgrade.
   */
  listOverdueOwners() {
    return this.prisma.user.findMany({
      where: {
        role: Role.OWNER,
        tier: { not: Tier.FREE },
        OR: [{ tierPaidThru: null }, { tierPaidThru: { lt: manilaToday() } }],
      },
      orderBy: { tierPaidThru: { sort: 'asc', nulls: 'first' } },
      select: OWNER_SELECT,
    });
  }

  /** Upgrade requests from owners; defaults to the actionable PENDING ones. */
  listUpgradeRequests(status?: UpgradeRequestStatus) {
    return this.prisma.upgradeRequest.findMany({
      where: status ? { status } : undefined,
      orderBy: { createdAt: 'desc' },
      include: UPGRADE_REQUEST_INCLUDE,
    });
  }

  /** Mark an upgrade request handled once the admin has acted on it. */
  async handleUpgradeRequest(id: string, actorId: string) {
    const existing = await this.prisma.upgradeRequest.findUnique({
      where: { id },
      select: { id: true, ownerId: true },
    });
    if (!existing) throw new NotFoundException('Upgrade request not found');
    const updated = await this.prisma.upgradeRequest.update({
      where: { id },
      data: { status: UpgradeRequestStatus.HANDLED },
      include: UPGRADE_REQUEST_INCLUDE,
    });
    await this.recordAudit(
      actorId,
      AuditAction.HANDLE_UPGRADE_REQUEST,
      'UpgradeRequest',
      id,
      { ownerId: existing.ownerId },
    );
    return updated;
  }

  /**
   * Marketing-site access requests (waitlist leads), newest first, paginated
   * (1-based; defaults page 1, limit 20 — capped by the DTO like the owners
   * list). Status is derived from `handledAt`: PENDING (the default) = not yet
   * handled, HANDLED = handled, ALL = both. Returns the page plus the total
   * count so the UI can render pagination.
   */
  async listWaitlistLeads(query: ListWaitlistQueryDto = {}) {
    const page = query.page ?? 1;
    const limit = query.limit ?? 20;
    const status = query.status ?? WaitlistStatusFilter.PENDING;
    const where: Prisma.WaitlistLeadWhereInput =
      status === WaitlistStatusFilter.ALL
        ? {}
        : {
            handledAt:
              status === WaitlistStatusFilter.PENDING ? null : { not: null },
          };
    const [data, total] = await this.prisma.$transaction([
      this.prisma.waitlistLead.findMany({
        where,
        orderBy: { createdAt: 'desc' },
        skip: (page - 1) * limit,
        take: limit,
      }),
      this.prisma.waitlistLead.count({ where }),
    ]);
    return { data, total, page, limit };
  }

  /**
   * Mark a waitlist lead handled once the admin has reached out. Idempotent:
   * an already-handled lead is returned unchanged (original `handledAt`
   * preserved, no duplicate audit row).
   */
  async handleWaitlistLead(id: string, actorId: string) {
    const existing = await this.prisma.waitlistLead.findUnique({
      where: { id },
    });
    if (!existing) throw new NotFoundException('Waitlist lead not found');
    if (existing.handledAt) return existing;
    const updated = await this.prisma.waitlistLead.update({
      where: { id },
      data: { handledAt: new Date() },
    });
    await this.recordAudit(
      actorId,
      AuditAction.HANDLE_WAITLIST_LEAD,
      'WaitlistLead',
      id,
      { email: existing.email },
    );
    return updated;
  }

  /**
   * Admin action audit trail, newest first, paginated (1-based; defaults page
   * 1, limit 50). Optional `targetId` filter drills into one entity's history.
   * Each entry carries `actor: { id, name, email } | null` resolved via
   * `actorId` (AuditLog has no FK relation — the trail is append-only and must
   * outlive its actors, so a deleted actor simply resolves to null). Returns
   * the page plus a total count.
   */
  async listAuditLogs(query: ListAuditLogsQueryDto = {}) {
    const page = query.page ?? 1;
    const limit = query.limit ?? 50;
    const where: Prisma.AuditLogWhereInput = query.targetId
      ? { targetId: query.targetId }
      : {};
    const [logs, total] = await this.prisma.$transaction([
      this.prisma.auditLog.findMany({
        where,
        orderBy: { createdAt: 'desc' },
        skip: (page - 1) * limit,
        take: limit,
      }),
      this.prisma.auditLog.count({ where }),
    ]);
    const actorIds = [...new Set(logs.map((l) => l.actorId))];
    const actors = actorIds.length
      ? await this.prisma.user.findMany({
          where: { id: { in: actorIds } },
          select: { id: true, name: true, email: true },
        })
      : [];
    const actorById = new Map(actors.map((a) => [a.id, a]));
    const data = logs.map((log) => ({
      ...log,
      actor: actorById.get(log.actorId) ?? null,
    }));
    return { data, total, page, limit };
  }

  /**
   * Platform-wide KPI counts for the admin console dashboard, aggregated in
   * SQL (one `count` per figure — no rows are downloaded just to be counted).
   * Bill figures cover LIVE bills only (voided excluded); "unpaid" means no
   * ACCEPTED payment at all (partially-paid bills are not counted), and
   * "overdue" narrows that to bills strictly past the Manila calendar date
   * plus the tenancy's grace period — same rule as the derived bill status
   * (date + integer is a plain day-shift in Postgres).
   */
  async getStats() {
    const today = manilaToday();
    const unpaidWhere: Prisma.BillWhereInput = {
      voidedAt: null,
      payments: { none: { status: PaymentStatus.ACCEPTED } },
    };
    const [
      owners,
      houses,
      tenants,
      activeTenancies,
      unpaidBills,
      overdueBillRows,
      pendingUpgradeRequests,
    ] = await this.prisma.$transaction([
      this.prisma.user.count({ where: { role: Role.OWNER } }),
      this.prisma.boardingHouse.count(),
      this.prisma.user.count({ where: { role: Role.TENANT } }),
      this.prisma.tenancy.count({ where: { status: TenancyStatus.ACTIVE } }),
      this.prisma.bill.count({ where: unpaidWhere }),
      this.prisma.$queryRaw<[{ count: number }]>`
        SELECT COUNT(*)::int AS "count"
        FROM "Bill" b
        JOIN "Tenancy" t ON t."id" = b."tenancyId"
        WHERE b."voidedAt" IS NULL
          AND NOT EXISTS (
            SELECT 1 FROM "PaymentSubmission" p
            WHERE p."billId" = b."id"
              AND p."status" = ${PaymentStatus.ACCEPTED}::"PaymentStatus"
          )
          AND b."dueDate" + t."graceDays" < ${today}
      `,
      this.prisma.upgradeRequest.count({
        where: { status: UpgradeRequestStatus.PENDING },
      }),
    ]);
    return {
      owners,
      houses,
      tenants,
      activeTenancies,
      unpaidBills,
      overdueBills: overdueBillRows[0]?.count ?? 0,
      pendingUpgradeRequests,
    };
  }

  /**
   * Support lookup of an invite code by its literal code (normalized the same
   * way registration normalizes it: trimmed + upper-cased). Returns the code
   * row with a derived status plus its tenancy → room → house → owner context
   * so support can see exactly what the code unlocks.
   */
  async lookupInviteCode(code: string) {
    const invite = await this.prisma.inviteCode.findUnique({
      where: { code: code.trim().toUpperCase() },
      include: { tenancy: { select: INVITE_CODE_TENANCY_SELECT } },
    });
    if (!invite) throw new NotFoundException('Invite code not found');
    return { ...invite, status: this.inviteCodeStatus(invite) };
  }

  /**
   * Void an unused invite code (support action, e.g. sent to the wrong
   * person). Implemented as expiring it now — registration already rejects
   * expired codes, and the row is kept for audit. A used code can't be voided
   * (409): the tenancy is already bound to a real account. The expiry write is
   * conditional on `usedAt: null` so a registration racing this call can't be
   * yanked out from under the winner.
   */
  async voidInviteCode(id: string, actorId: string) {
    const invite = await this.prisma.inviteCode.findUnique({
      where: { id },
      select: { id: true, code: true, usedAt: true, tenancyId: true },
    });
    if (!invite) throw new NotFoundException('Invite code not found');
    if (invite.usedAt) {
      throw new ConflictException('Invite code has already been used');
    }
    const now = new Date();
    const voided = await this.prisma.inviteCode.updateMany({
      where: { id, usedAt: null },
      data: { expiresAt: now },
    });
    if (voided.count === 0) {
      // Lost the race against a registration consuming the code.
      throw new ConflictException('Invite code has already been used');
    }
    await this.recordAudit(
      actorId,
      AuditAction.VOID_INVITE_CODE,
      'InviteCode',
      id,
      { code: invite.code, tenancyId: invite.tenancyId },
    );
    return { id: invite.id, code: invite.code, voidedAt: now };
  }

  private inviteCodeStatus(invite: {
    usedAt: Date | null;
    expiresAt: Date;
  }): InviteCodeStatus {
    if (invite.usedAt) return 'USED';
    if (invite.expiresAt < new Date()) return 'EXPIRED';
    return 'ACTIVE';
  }

  /**
   * Read-only support drill-down for one owner: their profile, their houses →
   * rooms → active tenancies, and a payments summary (counts/totals by status)
   * across all the owner's bills. Money stays in Decimal until serialised.
   */
  async getOwnerDetail(ownerId: string) {
    const owner = await this.prisma.user.findFirst({
      where: { id: ownerId, role: Role.OWNER },
      select: OWNER_SELECT,
    });
    if (!owner) throw new NotFoundException('Owner not found');

    const houses = await this.prisma.boardingHouse.findMany({
      where: { ownerId },
      orderBy: { createdAt: 'asc' },
      select: {
        id: true,
        name: true,
        address: true,
        lockedAt: true,
        rooms: {
          where: { archivedAt: null },
          orderBy: { name: 'asc' },
          select: {
            id: true,
            name: true,
            capacity: true,
            monthlyRate: true,
            lockedAt: true,
            tenancies: {
              where: { status: { not: TenancyStatus.ARCHIVED } },
              orderBy: { moveIn: 'asc' },
              select: {
                id: true,
                tenantName: true,
                status: true,
                monthlyRent: true,
                dueDay: true,
                moveIn: true,
              },
            },
          },
        },
      },
    });

    // Payments summary across every bill belonging to this owner — one SQL
    // GROUP BY instead of loading every submission row into memory.
    const grouped = await this.prisma.paymentSubmission.groupBy({
      by: ['status'],
      where: { bill: { tenancy: { room: { house: { ownerId } } } } },
      _count: { _all: true },
      _sum: { amount: true },
    });
    const bucketFor = (status: PaymentStatus) => {
      const g = grouped.find((row) => row.status === status);
      return {
        count: g?._count._all ?? 0,
        total: (g?._sum.amount ?? ZERO).toFixed(2),
      };
    };
    const paymentsSummary = {
      pending: bucketFor(PaymentStatus.PENDING),
      accepted: bucketFor(PaymentStatus.ACCEPTED),
      rejected: bucketFor(PaymentStatus.REJECTED),
      total: {
        count: grouped.reduce((n, g) => n + g._count._all, 0),
        total: sum(grouped.map((g) => g._sum.amount ?? ZERO)).toFixed(2),
      },
    };

    return {
      owner: { ...owner, houseCount: owner._count.houses },
      houses: houses.map((h) => ({
        ...h,
        rooms: h.rooms.map((r) => ({
          ...r,
          monthlyRate: r.monthlyRate.toFixed(2),
          tenancies: r.tenancies.map((t) => ({
            ...t,
            monthlyRent: t.monthlyRent.toFixed(2),
          })),
        })),
      })),
      paymentsSummary,
    };
  }

  /**
   * Read-only ordering visibility for support (IMPROVEMENTS §6): one owner's
   * orders across ALL of their houses, newest first and cursor-paginated
   * (same `{ items, nextCursor }` envelope as the ordering module's own
   * lists), optionally filtered to one OrderStatus. Each row carries what
   * support needs at a glance — tenant/house/room, line items, order total,
   * the linked bill's id + derived status (VOIDED overrides the
   * UNPAID/PARTIAL/PAID/OVERDUE the bill would otherwise carry, reusing the
   * same `withDerivedStatus` the bills module itself uses), and — for
   * REFUNDED orders — `refundDue`, the accepted-payments total on the linked
   * bill, matching how OrdersService.refund() computes it. Status counts are
   * folded into the response (one groupBy, unfiltered by the status query
   * param) so the console can render chips/totals without paging everything.
   * No mutations, no audit rows — this is a read.
   */
  async listOwnerOrders(ownerId: string, query: ListOwnerOrdersQueryDto = {}) {
    await this.requireOwner(ownerId);
    const limit = clampPageSize(query.limit);
    const where: Prisma.OrderWhereInput = {
      tenancy: { room: { house: { ownerId } } },
      ...(query.status ? { status: query.status } : {}),
    };

    const [rows, groups] = await Promise.all([
      this.prisma.order.findMany({
        where,
        orderBy: [{ createdAt: 'desc' }, { id: 'desc' }],
        // Over-fetch one row to detect whether a further page exists.
        take: limit + 1,
        ...(query.cursor ? { cursor: { id: query.cursor }, skip: 1 } : {}),
        include: {
          lines: true,
          tenancy: {
            select: {
              tenantName: true,
              graceDays: true,
              room: {
                select: { name: true, house: { select: { name: true } } },
              },
            },
          },
          bill: {
            select: {
              id: true,
              amount: true,
              dueDate: true,
              voidedAt: true,
              payments: {
                where: { status: PaymentStatus.ACCEPTED },
                select: { amount: true, status: true },
              },
            },
          },
        },
      }),
      this.prisma.order.groupBy({
        by: ['status'],
        where: { tenancy: { room: { house: { ownerId } } } },
        _count: { _all: true },
      }),
    ]);

    const { items, nextCursor } = toCursorPage(rows, limit);
    const today = manilaToday();
    const counts = Object.fromEntries(
      Object.values(OrderStatus).map((s) => [
        s,
        groups.find((g) => g.status === s)?._count._all ?? 0,
      ]),
    ) as Record<OrderStatus, number>;

    return {
      items: items.map((order) => {
        const total = sum(order.lines.map((l) => l.lineTotal));
        const bill = order.bill
          ? {
              id: order.bill.id,
              status: order.bill.voidedAt
                ? ('VOIDED' as const)
                : withDerivedStatus(order.bill, today, order.tenancy.graceDays)
                    .status,
            }
          : null;
        const refundDue =
          order.status === OrderStatus.REFUNDED
            ? sum((order.bill?.payments ?? []).map((p) => p.amount)).toFixed(2)
            : null;
        return {
          id: order.id,
          createdAt: order.createdAt,
          status: order.status,
          requestedSlot: order.requestedSlot,
          tenantName: order.tenancy.tenantName,
          houseName: order.tenancy.room.house.name,
          roomName: order.tenancy.room.name,
          lines: order.lines.map((l) => ({
            name: l.nameSnapshot,
            quantity: l.quantity,
            unitPrice: l.unitPriceSnapshot.toFixed(2),
            lineTotal: l.lineTotal.toFixed(2),
          })),
          total: total.toFixed(2),
          bill,
          refundDue,
        };
      }),
      nextCursor,
      counts: {
        ...counts,
        total: groups.reduce((n, g) => n + g._count._all, 0),
      },
    };
  }

  /**
   * Bulk "lock all over-cap": runs the vacant-only over-cap lock for this
   * owner at their CURRENT tier — the same logic the auto-downgrade cron and
   * setSubscription's downgrade path use (SubscriptionService.autoLockOverCap),
   * so nothing is duplicated here. Idempotent-friendly: nothing over cap
   * returns a zero-counts summary, not an error.
   */
  async lockOverCap(ownerId: string, actorId: string) {
    await this.requireOwner(ownerId);
    const summary = await this.subscription.autoLockOverCap(ownerId);
    await this.recordAudit(
      actorId,
      AuditAction.LOCK_OVER_CAP,
      'User',
      ownerId,
      summary,
    );
    return summary;
  }

  /**
   * Owner's houses/rooms with lock state + occupancy, plus tier-cap context,
   * for the admin lock-management view. Bounded queries: relation counts via
   * Prisma's filtered `_count`, not whole tenancy tables loaded into memory.
   */
  async getOwnerLocks(ownerId: string) {
    const owner = await this.requireOwner(ownerId);
    const caps = tierCaps(owner.tier);

    const houses = await this.prisma.boardingHouse.findMany({
      where: { ownerId },
      orderBy: { createdAt: 'asc' },
      select: {
        id: true,
        name: true,
        lockedAt: true,
        _count: { select: { rooms: { where: { archivedAt: null } } } },
        rooms: {
          where: { archivedAt: null },
          orderBy: { name: 'asc' },
          select: {
            id: true,
            name: true,
            lockedAt: true,
            _count: {
              select: {
                tenancies: {
                  where: {
                    status: { in: [TenancyStatus.ACTIVE, TenancyStatus.INVITED] },
                  },
                },
              },
            },
          },
        },
      },
    });

    const houseRows = houses.map((h) => {
      const rooms = h.rooms.map((r) => ({
        id: r.id,
        name: r.name,
        houseId: h.id,
        locked: r.lockedAt !== null,
        occupied: r._count.tenancies > 0,
      }));
      const activeRoomCount = rooms.filter((r) => !r.locked).length;
      return {
        house: {
          id: h.id,
          name: h.name,
          locked: h.lockedAt !== null,
          roomCount: h._count.rooms,
          activeRoomCount,
          occupied: rooms.some((r) => r.occupied),
          overCapRooms:
            h.lockedAt === null && isOverCap(activeRoomCount, caps.roomCap),
        },
        rooms,
      };
    });

    const activeHouses = houseRows.filter((h) => !h.house.locked).length;
    const overCapHouses = isOverCap(activeHouses, caps.houseCap);
    const overCap = overCapHouses || houseRows.some((h) => h.house.overCapRooms);

    return {
      tier: owner.tier,
      caps,
      usage: { activeHouses, totalHouses: houses.length },
      overCap,
      overCapHouses,
      houses: houseRows.map((h) => h.house),
      rooms: houseRows.flatMap((h) => h.rooms),
    };
  }

  /**
   * Admin explicit lock of one house. Delegates the vacant-only guard to
   * SubscriptionService (shared with the owner self-service path); this
   * layer only adds the audit row.
   */
  async lockHouse(houseId: string, actorId: string) {
    const house = await this.subscription.adminLockHouse(houseId);
    await this.recordAudit(
      actorId,
      AuditAction.LOCK_HOUSE,
      'BoardingHouse',
      houseId,
      { ownerId: house.ownerId },
    );
    return house;
  }

  /** Admin explicit unlock of one house (cap-gated, see SubscriptionService). */
  async unlockHouse(houseId: string, actorId: string) {
    const house = await this.subscription.adminUnlockHouse(houseId);
    await this.recordAudit(
      actorId,
      AuditAction.UNLOCK_HOUSE,
      'BoardingHouse',
      houseId,
      { ownerId: house.ownerId },
    );
    return house;
  }

  /** Admin explicit lock of one room (vacant-only, see SubscriptionService). */
  async lockRoom(roomId: string, actorId: string) {
    const room = await this.subscription.adminLockRoom(roomId);
    await this.recordAudit(actorId, AuditAction.LOCK_ROOM, 'Room', roomId, {
      ownerId: room.ownerId,
      houseId: room.houseId,
    });
    return room;
  }

  /** Admin explicit unlock of one room (cap-gated, see SubscriptionService). */
  async unlockRoom(roomId: string, actorId: string) {
    const room = await this.subscription.adminUnlockRoom(roomId);
    await this.recordAudit(actorId, AuditAction.UNLOCK_ROOM, 'Room', roomId, {
      ownerId: room.ownerId,
      houseId: room.houseId,
    });
    return room;
  }

  /**
   * A tenancy's statement of account for support. Delegates to the shared
   * StatementsService with an ADMIN viewer, which bypasses owner-scoping and
   * the Pro gate — no ledger logic is duplicated here.
   */
  getTenancySoa(
    actorId: string,
    tenancyId: string,
    from?: string,
    to?: string,
  ) {
    const viewer: AuthUser = { id: actorId, role: Role.ADMIN };
    return this.statements.buildStatement(viewer, tenancyId, from, to);
  }

  private async requireOwner(ownerId: string) {
    const owner = await this.prisma.user.findFirst({
      where: { id: ownerId, role: Role.OWNER },
      select: { id: true, tier: true },
    });
    if (!owner) throw new NotFoundException('Owner not found');
    return owner;
  }

  /**
   * Look up a target admin id. Unknown id → 404 (nothing there at all);
   * an id that resolves to a real user of a different role (e.g. an owner)
   * → 409 (a real conflict — the caller asked to manage the wrong kind of
   * account, not a missing one).
   */
  private async requireAdmin(adminId: string) {
    const admin = await this.prisma.user.findFirst({
      where: { id: adminId },
      select: { id: true, role: true },
    });
    if (!admin) throw new NotFoundException('Admin not found');
    if (admin.role !== Role.ADMIN) {
      throw new ConflictException('Target account is not an admin');
    }
    return admin;
  }
}
