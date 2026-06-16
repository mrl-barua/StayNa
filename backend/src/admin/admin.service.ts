import {
  BadRequestException,
  ConflictException,
  Injectable,
  NotFoundException,
} from '@nestjs/common';
import { Role, Tier, UpgradeRequestStatus } from '@prisma/client';
import * as bcrypt from 'bcrypt';
import { manilaToday } from '../bills/manila-date';
import { PrismaService } from '../prisma/prisma.service';
import { CreateOwnerDto, SetSubscriptionDto } from './dto/admin.dto';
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

@Injectable()
export class AdminService {
  constructor(private readonly prisma: PrismaService) {}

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

  /** All owners, newest first, with their boarding-house count. */
  listOwners() {
    return this.prisma.user.findMany({
      where: { role: Role.OWNER },
      orderBy: { createdAt: 'desc' },
      select: OWNER_SELECT,
    });
  }

  /** Re-roll an owner's password; returns the new plaintext once. */
  async resetPassword(ownerId: string) {
    const owner = await this.requireOwner(ownerId);
    const temporaryPassword = generateTempPassword();
    await this.prisma.user.update({
      where: { id: owner.id },
      data: { passwordHash: await bcrypt.hash(temporaryPassword, 10) },
    });
    // Invalidate existing sessions so the old password truly stops working.
    await this.prisma.refreshToken.deleteMany({ where: { userId: owner.id } });
    return { ownerId: owner.id, temporaryPassword };
  }

  /** Suspend or re-enable an owner. Suspending also kills active sessions. */
  async setActive(ownerId: string, active: boolean) {
    await this.requireOwner(ownerId);
    const owner = await this.prisma.user.update({
      where: { id: ownerId },
      data: { active },
      select: OWNER_SELECT,
    });
    if (!active) {
      await this.prisma.refreshToken.deleteMany({ where: { userId: ownerId } });
    }
    return owner;
  }

  /**
   * Set an owner's paid tier and/or record the offline payment's paid-through
   * date. No auto-locking: a downgrade may leave the owner over cap, which the
   * owner resolves via the choose-active flow. `tierPaidThru: null` clears it.
   */
  async setSubscription(ownerId: string, dto: SetSubscriptionDto) {
    if (dto.tier === undefined && dto.tierPaidThru === undefined) {
      throw new BadRequestException('Provide tier and/or tierPaidThru');
    }
    await this.requireOwner(ownerId);
    return this.prisma.user.update({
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
  async handleUpgradeRequest(id: string) {
    const existing = await this.prisma.upgradeRequest.findUnique({
      where: { id },
      select: { id: true },
    });
    if (!existing) throw new NotFoundException('Upgrade request not found');
    return this.prisma.upgradeRequest.update({
      where: { id },
      data: { status: UpgradeRequestStatus.HANDLED },
      include: UPGRADE_REQUEST_INCLUDE,
    });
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
