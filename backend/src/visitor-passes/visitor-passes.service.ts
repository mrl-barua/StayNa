import {
  BadRequestException,
  ConflictException,
  Injectable,
  NotFoundException,
} from '@nestjs/common';
import { Prisma, TenancyStatus, VisitorPassStatus } from '@prisma/client';
import { manilaToday } from '../bills/manila-date';
import { clampPageSize, toCursorPage } from '../common/pagination';
import { NotificationType } from '../notifications/notification-types';
import { NotificationsService } from '../notifications/notifications.service';
import { PrismaService } from '../prisma/prisma.service';
import {
  CreateVisitorPassDto,
  DenyVisitorPassDto,
  ListOwnerVisitorPassesQueryDto,
  ListVisitorPassesQueryDto,
} from './dto/visitor-passes.dto';

const TENANCY_CONTEXT = {
  select: {
    id: true,
    tenantName: true,
    room: { select: { name: true, house: { select: { name: true } } } },
  },
} satisfies Prisma.TenancyDefaultArgs;

const LIST_INCLUDE = {
  tenancy: TENANCY_CONTEXT,
} satisfies Prisma.VisitorPassInclude;

/** "2026-07-15" for a @db.Date value, for notification copy. */
function formatVisitDate(date: Date): string {
  return date.toISOString().slice(0, 10);
}

@Injectable()
export class VisitorPassesService {
  constructor(
    private readonly prisma: PrismaService,
    private readonly notifications: NotificationsService,
  ) {}

  /** Tenant requests a pass under their active tenancy; the owner is notified. */
  async create(userId: string, dto: CreateVisitorPassDto) {
    const tenancy = await this.prisma.tenancy.findFirst({
      where: { userId, status: TenancyStatus.ACTIVE },
      select: {
        id: true,
        tenantName: true,
        room: { select: { house: { select: { ownerId: true } } } },
      },
    });
    if (!tenancy) {
      throw new ConflictException(
        'You have no active tenancy to request under',
      );
    }

    // dto.visitDate is a validated plain YYYY-MM-DD, so this parses to UTC
    // midnight — directly comparable to manilaToday() and to @db.Date storage.
    const visitDate = new Date(dto.visitDate);
    if (visitDate < manilaToday()) {
      throw new BadRequestException('visitDate must be today or later');
    }

    const pass = await this.prisma.visitorPass.create({
      data: {
        tenancyId: tenancy.id,
        visitorName: dto.visitorName,
        visitDate,
        durationDays: dto.durationDays,
        note: dto.note,
      },
      include: LIST_INCLUDE,
    });

    await this.notifications.create({
      userId: tenancy.room.house.ownerId,
      type: NotificationType.VISITOR_PASS_REQUESTED,
      title: 'Visitor pass requested',
      // visitDate is a plain YYYY-MM-DD; show it as "Nov 29, 2026", not raw ISO.
      body: `${tenancy.tenantName} requested a pass for ${dto.visitorName} on ${new Date(
        `${dto.visitDate}T00:00:00Z`,
      ).toLocaleDateString('en-US', {
        month: 'short',
        day: 'numeric',
        year: 'numeric',
        timeZone: 'UTC',
      })}`,
      payload: { visitorPassId: pass.id },
    });

    return pass;
  }

  /**
   * The logged-in tenant's passes across their tenancies, newest first and
   * cursor-paginated (the payments envelope: `{ items, nextCursor }`, ordered
   * `(createdAt desc, id desc)` so the cursor is stable even when timestamps
   * tie). The optional `status` filter composes in the same where.
   */
  async listForTenant(userId: string, query: ListVisitorPassesQueryDto = {}) {
    const limit = clampPageSize(query.limit);
    const rows = await this.prisma.visitorPass.findMany({
      where: {
        tenancy: { userId },
        ...(query.status ? { status: query.status } : {}),
      },
      orderBy: [{ createdAt: 'desc' }, { id: 'desc' }],
      // Over-fetch one row to detect whether a further page exists.
      take: limit + 1,
      ...(query.cursor ? { cursor: { id: query.cursor }, skip: 1 } : {}),
      include: LIST_INCLUDE,
    });
    return toCursorPage(rows, limit);
  }

  /**
   * Passes across all of the owner's houses, newest first and cursor-paginated
   * like {@link listForTenant}, with tenancy/room/house context. Optional
   * `houseId` narrows to one house — a foreign houseId simply matches nothing
   * since the ownerId scope stays in the same where.
   */
  async listForOwner(
    ownerId: string,
    query: ListOwnerVisitorPassesQueryDto = {},
  ) {
    const limit = clampPageSize(query.limit);
    const rows = await this.prisma.visitorPass.findMany({
      where: {
        tenancy: {
          room: {
            ...(query.houseId ? { houseId: query.houseId } : {}),
            house: { ownerId },
          },
        },
        ...(query.status ? { status: query.status } : {}),
      },
      orderBy: [{ createdAt: 'desc' }, { id: 'desc' }],
      take: limit + 1,
      ...(query.cursor ? { cursor: { id: query.cursor }, skip: 1 } : {}),
      include: LIST_INCLUDE,
    });
    return toCursorPage(rows, limit);
  }

  /** Tenant withdraws their own still-PENDING pass. */
  async cancel(userId: string, passId: string) {
    const pass = await this.prisma.visitorPass.findFirst({
      where: { id: passId, tenancy: { userId } },
      select: { id: true, status: true },
    });
    if (!pass) throw new NotFoundException('Visitor pass not found');
    if (pass.status !== VisitorPassStatus.PENDING) {
      throw new ConflictException('This visitor pass has already been decided');
    }

    await this.transition(passId, { status: VisitorPassStatus.CANCELLED });

    return this.prisma.visitorPass.findUniqueOrThrow({
      where: { id: passId },
      include: LIST_INCLUDE,
    });
  }

  /** Owner approves a pending pass; the tenant is notified after the transition. */
  async approve(ownerId: string, passId: string) {
    const pass = await this.assertPendingAndOwned(ownerId, passId);

    await this.transition(passId, {
      status: VisitorPassStatus.APPROVED,
      decidedAt: new Date(),
    });

    // Notify only after the transition actually happened (transition() 409s
    // the loser of a concurrent approve/deny race — the payments fix).
    const updated = await this.prisma.visitorPass.findUniqueOrThrow({
      where: { id: passId },
      include: LIST_INCLUDE,
    });
    await this.notifyTenant(
      pass,
      'Visitor pass approved',
      `Your visitor pass for ${pass.visitorName} on ${formatVisitDate(pass.visitDate)} was approved`,
    );
    return updated;
  }

  /** Owner denies a pending pass (optional note); the tenant is notified after. */
  async deny(ownerId: string, passId: string, dto: DenyVisitorPassDto) {
    const pass = await this.assertPendingAndOwned(ownerId, passId);

    await this.transition(passId, {
      status: VisitorPassStatus.DENIED,
      decisionNote: dto.decisionNote,
      decidedAt: new Date(),
    });

    const updated = await this.prisma.visitorPass.findUniqueOrThrow({
      where: { id: passId },
      include: LIST_INCLUDE,
    });
    const reason = dto.decisionNote ? `: ${dto.decisionNote}` : '';
    await this.notifyTenant(
      pass,
      'Visitor pass denied',
      `Your visitor pass for ${pass.visitorName} on ${formatVisitDate(pass.visitDate)} was denied${reason}`,
    );
    return updated;
  }

  /**
   * Conditional PENDING → decided/cancelled transition. `updateMany` filtered
   * on the current status makes the check-and-write atomic: of two concurrent
   * decisions exactly one matches a still-PENDING row; the other gets 0 rows
   * and a 409, so double decisions (and double notifications) cannot happen.
   */
  private async transition(
    passId: string,
    data: Prisma.VisitorPassUpdateManyMutationInput,
  ) {
    const { count } = await this.prisma.visitorPass.updateMany({
      where: { id: passId, status: VisitorPassStatus.PENDING },
      data,
    });
    if (count === 0) {
      throw new ConflictException('This visitor pass has already been decided');
    }
  }

  private async assertPendingAndOwned(ownerId: string, passId: string) {
    const pass = await this.prisma.visitorPass.findFirst({
      where: { id: passId, tenancy: { room: { house: { ownerId } } } },
      select: {
        id: true,
        status: true,
        visitorName: true,
        visitDate: true,
        tenancy: { select: { userId: true } },
      },
    });
    if (!pass) throw new NotFoundException('Visitor pass not found');
    if (pass.status !== VisitorPassStatus.PENDING) {
      throw new ConflictException('This visitor pass has already been decided');
    }
    return pass;
  }

  private async notifyTenant(
    pass: { id: string; tenancy: { userId: string | null } },
    title: string,
    body: string,
  ) {
    if (!pass.tenancy.userId) return; // tenant never registered
    await this.notifications.create({
      userId: pass.tenancy.userId,
      type: NotificationType.VISITOR_PASS_DECIDED,
      title,
      body,
      payload: { visitorPassId: pass.id },
    });
  }
}
