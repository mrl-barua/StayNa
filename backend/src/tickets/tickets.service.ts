import {
  ConflictException,
  Injectable,
  NotFoundException,
} from '@nestjs/common';
import { Prisma, Role, TenancyStatus, TicketStatus } from '@prisma/client';
import type { AuthUser } from '../common/decorators/current-user.decorator';
import { NotificationType } from '../notifications/notification-types';
import { NotificationsService } from '../notifications/notifications.service';
import { PrismaService } from '../prisma/prisma.service';
import { UploadsService } from '../uploads/uploads.service';
import {
  AddCommentDto,
  CreateTicketDto,
  UpdateTicketStatusDto,
} from './dto/tickets.dto';

const STATUS_LABEL: Record<TicketStatus, string> = {
  OPEN: 'Open',
  IN_PROGRESS: 'In progress',
  RESOLVED: 'Resolved',
};

const TENANCY_CONTEXT = {
  select: {
    id: true,
    tenantName: true,
    room: { select: { name: true, house: { select: { name: true } } } },
  },
} satisfies Prisma.TenancyDefaultArgs;

const LIST_INCLUDE = {
  tenancy: TENANCY_CONTEXT,
  _count: { select: { comments: true, photos: true } },
} satisfies Prisma.TicketInclude;

const DETAIL_INCLUDE = {
  tenancy: TENANCY_CONTEXT,
  photos: { orderBy: { createdAt: 'asc' } },
  comments: {
    orderBy: { createdAt: 'asc' },
    include: { author: { select: { id: true, name: true, role: true } } },
  },
} satisfies Prisma.TicketInclude;

/** Visibility filter (DESIGN.md: only the filing tenant and the owner). */
function visibleTo(user: AuthUser): Prisma.TenancyWhereInput {
  return user.role === Role.OWNER
    ? { room: { house: { ownerId: user.id } } }
    : { userId: user.id };
}

@Injectable()
export class TicketsService {
  constructor(
    private readonly prisma: PrismaService,
    private readonly uploads: UploadsService,
    private readonly notifications: NotificationsService,
  ) {}

  /** Tenant files a ticket (with optional photos) under their active tenancy. */
  async create(
    userId: string,
    dto: CreateTicketDto,
    photos: Express.Multer.File[],
  ) {
    const tenancy = await this.prisma.tenancy.findFirst({
      where: { userId, status: TenancyStatus.ACTIVE },
      select: {
        id: true,
        tenantName: true,
        room: { select: { house: { select: { ownerId: true } } } },
      },
    });
    if (!tenancy) {
      throw new ConflictException('You have no active tenancy to file under');
    }

    const paths: string[] = [];
    for (const photo of photos) {
      paths.push(await this.uploads.saveImage(photo, 'tickets'));
    }

    let ticket;
    try {
      ticket = await this.prisma.ticket.create({
        data: {
          tenancyId: tenancy.id,
          category: dto.category,
          title: dto.title,
          description: dto.description,
          photos: { create: paths.map((path) => ({ path })) },
        },
        include: DETAIL_INCLUDE,
      });
    } catch (e) {
      // No ticket row references the blobs — reclaim them (best-effort).
      await Promise.all(paths.map((path) => this.uploads.deleteImage(path)));
      throw e;
    }

    await this.notifications.create({
      userId: tenancy.room.house.ownerId,
      type: NotificationType.TICKET_CREATED,
      title: 'New ticket',
      body: `${tenancy.tenantName} filed "${dto.title}"`,
      payload: { ticketId: ticket.id },
    });

    return ticket;
  }

  /** The logged-in tenant's tickets, newest first. */
  async listForTenant(userId: string, status?: TicketStatus) {
    return this.prisma.ticket.findMany({
      where: { tenancy: { userId }, ...(status ? { status } : {}) },
      orderBy: { createdAt: 'desc' },
      include: LIST_INCLUDE,
    });
  }

  /**
   * Tickets across all of the owner's houses, newest first. Optional `houseId`
   * narrows to one house — a foreign houseId simply matches nothing since the
   * ownerId scope stays in the same where.
   */
  async listForOwner(ownerId: string, status?: TicketStatus, houseId?: string) {
    return this.prisma.ticket.findMany({
      where: {
        tenancy: {
          room: { ...(houseId ? { houseId } : {}), house: { ownerId } },
        },
        ...(status ? { status } : {}),
      },
      orderBy: { createdAt: 'desc' },
      include: LIST_INCLUDE,
    });
  }

  /** Full ticket with photos and the comment thread. */
  async detail(user: AuthUser, ticketId: string) {
    const ticket = await this.prisma.ticket.findFirst({
      where: { id: ticketId, tenancy: visibleTo(user) },
      include: DETAIL_INCLUDE,
    });
    if (!ticket) throw new NotFoundException('Ticket not found');
    return ticket;
  }

  /** Owner moves the ticket through its lifecycle; the tenant is notified. */
  async updateStatus(
    ownerId: string,
    ticketId: string,
    dto: UpdateTicketStatusDto,
  ) {
    const ticket = await this.prisma.ticket.findFirst({
      where: { id: ticketId, tenancy: { room: { house: { ownerId } } } },
      select: {
        id: true,
        title: true,
        status: true,
        tenancy: { select: { userId: true } },
      },
    });
    if (!ticket) throw new NotFoundException('Ticket not found');
    if (ticket.status === dto.status) {
      throw new ConflictException(
        `Ticket is already ${STATUS_LABEL[dto.status]}`,
      );
    }

    const updated = await this.prisma.ticket.update({
      where: { id: ticketId },
      data: { status: dto.status },
      include: DETAIL_INCLUDE,
    });

    if (ticket.tenancy.userId) {
      await this.notifications.create({
        userId: ticket.tenancy.userId,
        type: NotificationType.TICKET_UPDATED,
        title: 'Ticket updated',
        body: `"${ticket.title}" is now ${STATUS_LABEL[dto.status]}`,
        payload: { ticketId },
      });
    }

    return updated;
  }

  /** Either party comments; the other party is notified. */
  async addComment(user: AuthUser, ticketId: string, dto: AddCommentDto) {
    const ticket = await this.prisma.ticket.findFirst({
      where: { id: ticketId, tenancy: visibleTo(user) },
      select: {
        id: true,
        title: true,
        tenancy: {
          select: {
            userId: true,
            room: { select: { house: { select: { ownerId: true } } } },
          },
        },
      },
    });
    if (!ticket) throw new NotFoundException('Ticket not found');

    const comment = await this.prisma.ticketComment.create({
      data: { ticketId, authorId: user.id, body: dto.body },
      include: { author: { select: { id: true, name: true, role: true } } },
    });

    const recipient =
      user.role === Role.OWNER
        ? ticket.tenancy.userId // null if the tenant never registered
        : ticket.tenancy.room.house.ownerId;
    if (recipient) {
      await this.notifications.create({
        userId: recipient,
        type: NotificationType.TICKET_COMMENTED,
        title: 'New comment',
        body: `${comment.author.name} commented on "${ticket.title}"`,
        payload: { ticketId },
      });
    }

    return comment;
  }
}
