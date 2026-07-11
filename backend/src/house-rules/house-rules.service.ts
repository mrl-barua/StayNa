import {
  BadRequestException,
  ConflictException,
  Injectable,
  NotFoundException,
} from '@nestjs/common';
import { TenancyStatus } from '@prisma/client';
import { appendAudit, OwnerAuditAction } from '../common/audit';
import { NotificationType } from '../notifications/notification-types';
import { NotificationsService } from '../notifications/notifications.service';
import { PrismaService } from '../prisma/prisma.service';
import { CreateHouseRuleDto, UpdateHouseRuleDto } from './dto/house-rules.dto';

/**
 * House rules & policies. The owner curates an ordered list of rules per house
 * (curfew, visitors, noise, ...); tenants read the list for the house behind
 * their ACTIVE tenancy and may acknowledge it once per tenancy. The
 * acknowledgement is version-free: rule edits never reset it — it simply
 * records that the tenant confirmed reading the rules at that moment.
 */
@Injectable()
export class HouseRulesService {
  constructor(
    private readonly prisma: PrismaService,
    private readonly notifications: NotificationsService,
  ) {}

  // --- Owner ---

  /** A house's rules in display order. Readable on archived houses too. */
  async listForHouse(ownerId: string, houseId: string) {
    await this.assertHouseOwned(ownerId, houseId);
    return this.prisma.houseRule.findMany({
      where: { houseId },
      orderBy: [{ sortOrder: 'asc' }, { createdAt: 'asc' }],
    });
  }

  async create(ownerId: string, houseId: string, dto: CreateHouseRuleDto) {
    const house = await this.assertHouseOwned(ownerId, houseId);
    if (house.archivedAt) {
      throw new ConflictException('Archived houses cannot receive new rules');
    }
    return this.prisma.$transaction(async (tx) => {
      // Append at the end of the current order.
      const last = await tx.houseRule.aggregate({
        where: { houseId },
        _max: { sortOrder: true },
      });
      const rule = await tx.houseRule.create({
        data: {
          houseId,
          title: dto.title,
          body: dto.body,
          sortOrder: (last._max.sortOrder ?? -1) + 1,
        },
      });
      await appendAudit(tx, {
        actorId: ownerId,
        action: OwnerAuditAction.CREATE_HOUSE_RULE,
        targetType: 'HouseRule',
        targetId: rule.id,
        metadata: { houseId, title: dto.title },
      });
      return rule;
    });
  }

  async update(
    ownerId: string,
    houseId: string,
    ruleId: string,
    dto: UpdateHouseRuleDto,
  ) {
    const house = await this.assertHouseOwned(ownerId, houseId);
    if (house.archivedAt) {
      throw new ConflictException(
        'Rules on an archived house are read-only',
      );
    }
    await this.assertRuleInHouse(houseId, ruleId);
    return this.prisma.$transaction(async (tx) => {
      const rule = await tx.houseRule.update({
        where: { id: ruleId },
        data: { title: dto.title, body: dto.body },
      });
      await appendAudit(tx, {
        actorId: ownerId,
        action: OwnerAuditAction.UPDATE_HOUSE_RULE,
        targetType: 'HouseRule',
        targetId: ruleId,
        metadata: { houseId, ...dto },
      });
      return rule;
    });
  }

  async remove(ownerId: string, houseId: string, ruleId: string) {
    const house = await this.assertHouseOwned(ownerId, houseId);
    if (house.archivedAt) {
      throw new ConflictException(
        'Rules on an archived house are read-only',
      );
    }
    const rule = await this.assertRuleInHouse(houseId, ruleId);
    return this.prisma.$transaction(async (tx) => {
      await tx.houseRule.delete({ where: { id: ruleId } });
      await appendAudit(tx, {
        actorId: ownerId,
        action: OwnerAuditAction.DELETE_HOUSE_RULE,
        targetType: 'HouseRule',
        targetId: ruleId,
        metadata: { houseId, title: rule.title },
      });
      return { deleted: true };
    });
  }

  /**
   * Rewrite the display order: `ruleIds` must be exactly the house's rule ids
   * (a permutation), each rule's sortOrder becomes its array index. Exact-set
   * matching keeps a stale client from silently dropping or duplicating rows.
   */
  async reorder(ownerId: string, houseId: string, ruleIds: string[]) {
    const house = await this.assertHouseOwned(ownerId, houseId);
    if (house.archivedAt) {
      throw new ConflictException(
        'Rules on an archived house are read-only',
      );
    }
    const existing = await this.prisma.houseRule.findMany({
      where: { houseId },
      select: { id: true },
    });
    const existingIds = new Set(existing.map((r) => r.id));
    const uniqueIncoming = new Set(ruleIds);
    if (
      uniqueIncoming.size !== ruleIds.length ||
      existingIds.size !== ruleIds.length ||
      ruleIds.some((id) => !existingIds.has(id))
    ) {
      throw new BadRequestException(
        "ruleIds must contain exactly the house's rule ids, each once",
      );
    }
    return this.prisma.$transaction(async (tx) => {
      for (const [index, id] of ruleIds.entries()) {
        await tx.houseRule.update({
          where: { id },
          data: { sortOrder: index },
        });
      }
      await appendAudit(tx, {
        actorId: ownerId,
        action: OwnerAuditAction.REORDER_HOUSE_RULES,
        targetType: 'BoardingHouse',
        targetId: houseId,
        metadata: { ruleIds },
      });
      return tx.houseRule.findMany({
        where: { houseId },
        orderBy: [{ sortOrder: 'asc' }, { createdAt: 'asc' }],
      });
    });
  }

  // --- Tenant ---

  /**
   * The rules of the house behind the caller's ACTIVE tenancy, plus whether
   * (and when) that tenancy has acknowledged them. No active tenancy is not an
   * error — it reads as "no rules for you" so the screen degrades gracefully.
   */
  async rulesForMe(userId: string) {
    const tenancy = await this.prisma.tenancy.findFirst({
      where: { userId, status: TenancyStatus.ACTIVE },
      select: {
        room: { select: { houseId: true } },
        rulesAcknowledgement: { select: { acknowledgedAt: true } },
      },
    });
    if (!tenancy) return { rules: [], acknowledgedAt: null };
    const rules = await this.prisma.houseRule.findMany({
      where: { houseId: tenancy.room.houseId },
      orderBy: [{ sortOrder: 'asc' }, { createdAt: 'asc' }],
    });
    return {
      rules,
      acknowledgedAt: tenancy.rulesAcknowledgement?.acknowledgedAt ?? null,
    };
  }

  /**
   * Record that the caller's ACTIVE tenancy acknowledged the house rules.
   * Idempotent: a repeat call returns the original acknowledgedAt (the upsert's
   * empty update also makes a create/create race collapse to one row). The
   * owner is notified on the first acknowledgement only.
   */
  async acknowledge(userId: string) {
    const tenancy = await this.prisma.tenancy.findFirst({
      where: { userId, status: TenancyStatus.ACTIVE },
      select: {
        id: true,
        tenantName: true,
        rulesAcknowledgement: { select: { acknowledgedAt: true } },
        room: {
          select: { house: { select: { ownerId: true, name: true } } },
        },
      },
    });
    if (!tenancy) throw new NotFoundException('No active tenancy');
    if (tenancy.rulesAcknowledgement) {
      return { acknowledgedAt: tenancy.rulesAcknowledgement.acknowledgedAt };
    }
    const ack = await this.prisma.houseRuleAcknowledgement.upsert({
      where: { tenancyId: tenancy.id },
      create: { tenancyId: tenancy.id },
      update: {},
    });
    await this.notifications.create({
      userId: tenancy.room.house.ownerId,
      type: NotificationType.HOUSE_RULES_ACKNOWLEDGED,
      title: 'House rules acknowledged',
      body: `${tenancy.tenantName} acknowledged the house rules of ${tenancy.room.house.name}.`,
      payload: { tenancyId: tenancy.id },
    });
    return { acknowledgedAt: ack.acknowledgedAt };
  }

  // --- Guards ---

  private async assertHouseOwned(ownerId: string, houseId: string) {
    const house = await this.prisma.boardingHouse.findFirst({
      where: { id: houseId, ownerId },
      select: { id: true, archivedAt: true },
    });
    if (!house) throw new NotFoundException('Boarding house not found');
    return house;
  }

  private async assertRuleInHouse(houseId: string, ruleId: string) {
    const rule = await this.prisma.houseRule.findFirst({
      where: { id: ruleId, houseId },
    });
    if (!rule) throw new NotFoundException('House rule not found');
    return rule;
  }
}
