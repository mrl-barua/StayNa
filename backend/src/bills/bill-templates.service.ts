import {
  ConflictException,
  Injectable,
  NotFoundException,
} from '@nestjs/common';
import { Prisma, TenancyStatus } from '@prisma/client';
import { appendAudit, OwnerAuditAction } from '../common/audit';
import { PrismaService } from '../prisma/prisma.service';
import {
  CreateBillTemplateDto,
  UpdateBillTemplateDto,
} from './dto/bill-templates.dto';

/**
 * Recurring non-rent billing (utility templates). The owner configures a
 * template once ("Electricity", ₱450, due day 5); TemplateBillsCron issues one
 * EXTRA bill per target tenancy per period. House-wide templates (no tenancyId)
 * fan out to every ACTIVE tenancy in the house; tenancy-scoped ones bill just
 * that tenancy. Templates are never deleted — deactivation sets `active =
 * false` so generated bills keep their provenance FK.
 */
@Injectable()
export class BillTemplatesService {
  constructor(private readonly prisma: PrismaService) {}

  async create(ownerId: string, houseId: string, dto: CreateBillTemplateDto) {
    const house = await this.assertHouseOwned(ownerId, houseId);
    if (house.archivedAt) {
      throw new ConflictException(
        'Archived houses cannot receive new bill templates',
      );
    }
    if (dto.tenancyId) {
      // The scoping tenancy must live in THIS house and still be billable —
      // a foreign/unknown id reads as not-found (no existence oracle).
      const tenancy = await this.prisma.tenancy.findFirst({
        where: {
          id: dto.tenancyId,
          room: { houseId },
          status: { not: TenancyStatus.ARCHIVED },
        },
        select: { id: true },
      });
      if (!tenancy) {
        throw new NotFoundException('Tenancy not found in this house');
      }
    }
    return this.prisma.$transaction(async (tx) => {
      const template = await tx.billTemplate.create({
        data: {
          houseId,
          tenancyId: dto.tenancyId ?? null,
          description: dto.description,
          amount: new Prisma.Decimal(dto.amount),
          dueDay: dto.dueDay,
        },
      });
      await appendAudit(tx, {
        actorId: ownerId,
        action: OwnerAuditAction.CREATE_BILL_TEMPLATE,
        targetType: 'BillTemplate',
        targetId: template.id,
        metadata: {
          houseId,
          tenancyId: dto.tenancyId ?? null,
          description: dto.description,
          amount: dto.amount,
          dueDay: dto.dueDay,
        },
      });
      return template;
    });
  }

  /** All of a house's templates, inactive included (flagged via `active`). */
  async listForHouse(ownerId: string, houseId: string) {
    await this.assertHouseOwned(ownerId, houseId);
    return this.prisma.billTemplate.findMany({
      where: { houseId },
      orderBy: { createdAt: 'asc' },
    });
  }

  async update(ownerId: string, templateId: string, dto: UpdateBillTemplateDto) {
    await this.assertTemplateOwned(ownerId, templateId);
    return this.prisma.$transaction(async (tx) => {
      const template = await tx.billTemplate.update({
        where: { id: templateId },
        data: {
          description: dto.description,
          amount:
            dto.amount !== undefined
              ? new Prisma.Decimal(dto.amount)
              : undefined,
          dueDay: dto.dueDay,
          active: dto.active,
        },
      });
      await appendAudit(tx, {
        actorId: ownerId,
        action: OwnerAuditAction.UPDATE_BILL_TEMPLATE,
        targetType: 'BillTemplate',
        targetId: templateId,
        metadata: { ...dto },
      });
      return template;
    });
  }

  /** Stop monthly generation. Idempotent: deactivating twice is a no-op. */
  async deactivate(ownerId: string, templateId: string) {
    const existing = await this.assertTemplateOwned(ownerId, templateId);
    if (!existing.active) return existing;
    return this.prisma.$transaction(async (tx) => {
      const template = await tx.billTemplate.update({
        where: { id: templateId },
        data: { active: false },
      });
      await appendAudit(tx, {
        actorId: ownerId,
        action: OwnerAuditAction.DEACTIVATE_BILL_TEMPLATE,
        targetType: 'BillTemplate',
        targetId: templateId,
      });
      return template;
    });
  }

  private async assertHouseOwned(ownerId: string, houseId: string) {
    const house = await this.prisma.boardingHouse.findFirst({
      where: { id: houseId, ownerId },
      select: { id: true, archivedAt: true },
    });
    if (!house) throw new NotFoundException('Boarding house not found');
    return house;
  }

  private async assertTemplateOwned(ownerId: string, templateId: string) {
    const template = await this.prisma.billTemplate.findFirst({
      where: { id: templateId, house: { ownerId } },
    });
    if (!template) throw new NotFoundException('Bill template not found');
    return template;
  }
}
