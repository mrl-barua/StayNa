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
import {
  CreateOwnerDto,
  ListAuditLogsQueryDto,
  ListOwnersQueryDto,
  SetSubscriptionDto,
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
  createdAt: true,
  _count: { select: { houses: true } },
} as const;

/** Owner summary on each upgrade request, so the admin sees who's asking. */
const UPGRADE_REQUEST_INCLUDE = {
  owner: { select: { id: true, name: true, email: true, tier: true } },
} as const;

/** Audit action names — kept as constants so reads and writes never drift. */
export const AuditAction = {
  SET_TIER: 'SET_TIER',
  SET_ACTIVE: 'SET_ACTIVE',
  RESET_PASSWORD: 'RESET_PASSWORD',
  HANDLE_UPGRADE_REQUEST: 'HANDLE_UPGRADE_REQUEST',
} as const;

const ZERO = new Prisma.Decimal(0);
const sum = (xs: Prisma.Decimal[]) => xs.reduce((a, b) => a.plus(b), ZERO);

@Injectable()
export class AdminService {
  constructor(
    private readonly prisma: PrismaService,
    private readonly statements: StatementsService,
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
        data: { actorId, action, targetType, targetId: targetId ?? null, metadata },
      })
      .catch(() => undefined);
  }

  /**
   * Create an owner with a generated temporary password. The plaintext is
   * returned ONCE (only here) for the admin to hand over; only the hash is
   * stored.
   */
  async createOwner(dto: CreateOwnerDto) {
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
      },
      select: OWNER_SELECT,
    });
    return { owner, temporaryPassword };
  }

  /**
   * Owners, newest first, with their boarding-house count. Optional
   * case-insensitive search over name/email and page/limit pagination
   * (1-based; defaults page 1, limit 20). Returns the page plus the total
   * count so the UI can render pagination.
   */
  async listOwners(query: ListOwnersQueryDto = {}) {
    const page = query.page ?? 1;
    const limit = query.limit ?? 20;
    const search = query.search?.trim();
    const where: Prisma.UserWhereInput = {
      role: Role.OWNER,
      ...(search
        ? {
            OR: [
              { name: { contains: search, mode: 'insensitive' } },
              { email: { contains: search, mode: 'insensitive' } },
            ],
          }
        : {}),
    };
    const [data, total] = await this.prisma.$transaction([
      this.prisma.user.findMany({
        where,
        orderBy: { createdAt: 'desc' },
        skip: (page - 1) * limit,
        take: limit,
        select: OWNER_SELECT,
      }),
      this.prisma.user.count({ where }),
    ]);
    return { data, total, page, limit };
  }

  /** Re-roll an owner's password; returns the new plaintext once. */
  async resetPassword(ownerId: string, actorId: string) {
    const owner = await this.requireOwner(ownerId);
    const temporaryPassword = generateTempPassword();
    await this.prisma.user.update({
      where: { id: owner.id },
      data: { passwordHash: await bcrypt.hash(temporaryPassword, 10) },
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
   * Set an owner's paid tier and/or record the offline payment's paid-through
   * date. No auto-locking: a downgrade may leave the owner over cap, which the
   * owner resolves via the choose-active flow. `tierPaidThru: null` clears it.
   */
  async setSubscription(
    ownerId: string,
    dto: SetSubscriptionDto,
    actorId: string,
  ) {
    if (dto.tier === undefined && dto.tierPaidThru === undefined) {
      throw new BadRequestException('Provide tier and/or tierPaidThru');
    }
    await this.requireOwner(ownerId);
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
    await this.recordAudit(actorId, AuditAction.SET_TIER, 'User', ownerId, {
      tier: dto.tier ?? null,
      tierPaidThru: dto.tierPaidThru ?? null,
    });
    return owner;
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
   * Admin action audit trail, newest first, paginated (1-based; defaults page
   * 1, limit 50). Optional `targetId` filter drills into one entity's history.
   * Returns the page plus a total count.
   */
  async listAuditLogs(query: ListAuditLogsQueryDto = {}) {
    const page = query.page ?? 1;
    const limit = query.limit ?? 50;
    const where: Prisma.AuditLogWhereInput = query.targetId
      ? { targetId: query.targetId }
      : {};
    const [data, total] = await this.prisma.$transaction([
      this.prisma.auditLog.findMany({
        where,
        orderBy: { createdAt: 'desc' },
        skip: (page - 1) * limit,
        take: limit,
      }),
      this.prisma.auditLog.count({ where }),
    ]);
    return { data, total, page, limit };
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

    // Payments summary across every bill belonging to this owner.
    const payments = await this.prisma.paymentSubmission.findMany({
      where: { bill: { tenancy: { room: { house: { ownerId } } } } },
      select: { amount: true, status: true },
    });
    const byStatus = (status: PaymentStatus) =>
      payments.filter((p) => p.status === status);
    const paymentsSummary = {
      pending: this.statusBucket(byStatus(PaymentStatus.PENDING)),
      accepted: this.statusBucket(byStatus(PaymentStatus.ACCEPTED)),
      rejected: this.statusBucket(byStatus(PaymentStatus.REJECTED)),
      total: this.statusBucket(payments),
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

  private statusBucket(rows: { amount: Prisma.Decimal }[]) {
    return { count: rows.length, total: sum(rows.map((r) => r.amount)).toFixed(2) };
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
      select: { id: true },
    });
    if (!owner) throw new NotFoundException('Owner not found');
    return owner;
  }
}
