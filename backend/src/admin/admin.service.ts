import {
  BadRequestException,
  ConflictException,
  Injectable,
  NotFoundException,
} from '@nestjs/common';
import {
  PaymentStatus,
  Prisma,
  Role,
  TenancyStatus,
  Tier,
  UpgradeRequestStatus,
} from '@prisma/client';
import * as bcrypt from 'bcrypt';
import { manilaToday } from '../bills/manila-date';
import type { AuthUser } from '../common/decorators/current-user.decorator';
import { PrismaService } from '../prisma/prisma.service';
import { StatementsService } from '../statements/statements.service';
import { SubscriptionService } from '../subscription/subscription.service';
import { tierRank } from '../subscription/tier-sizing';
import {
  CreateAdminDto,
  CreateOwnerDto,
  ListAuditLogsQueryDto,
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
