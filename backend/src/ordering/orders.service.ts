import {
  BadRequestException,
  ConflictException,
  ForbiddenException,
  Injectable,
  NotFoundException,
} from '@nestjs/common';
import { OrderStatus, Prisma, Role, TenancyStatus } from '@prisma/client';
import type { AuthUser } from '../common/decorators/current-user.decorator';
import { BillsService } from '../bills/bills.service';
import { VoidBillDto } from '../bills/dto/bills.dto';
import { NotificationsService } from '../notifications/notifications.service';
import { NotificationType } from '../notifications/notification-types';
import {
  CursorPageQueryDto,
  clampPageSize,
  toCursorPage,
} from '../common/pagination';
import { PrismaService } from '../prisma/prisma.service';
import { CatalogService } from './catalog.service';

interface PlaceOrderInput {
  lines: { catalogItemId: string; quantity: number }[];
  note?: string;
}

@Injectable()
export class OrdersService {
  constructor(
    private readonly prisma: PrismaService,
    private readonly catalog: CatalogService,
    private readonly bills: BillsService,
    private readonly notifications: NotificationsService,
  ) {}

  async placeOrder(user: AuthUser, tenancyId: string, dto: PlaceOrderInput) {
    if (!dto.lines?.length) {
      throw new BadRequestException('An order needs at least one item.');
    }
    const tenancy = await this.prisma.tenancy.findFirst({
      where: { id: tenancyId, userId: user.id },
      select: {
        id: true,
        status: true,
        room: {
          select: {
            house: {
              select: { id: true, ownerId: true, orderingEnabled: true },
            },
          },
        },
      },
    });
    if (!tenancy) throw new NotFoundException('Tenancy not found');
    if (tenancy.status === TenancyStatus.ARCHIVED) {
      throw new ConflictException('Archived tenancies cannot place orders.');
    }
    const house = tenancy.room.house;
    await this.catalog.assertOwnerPro(house.ownerId);
    if (!house.orderingEnabled) {
      throw new ForbiddenException('Ordering is not enabled for this house.');
    }

    // Re-read each item from the house's live catalog; reject anything missing,
    // archived, unavailable, or from another house. Snapshot name + price.
    const ids = dto.lines.map((l) => l.catalogItemId);
    const items = await this.prisma.catalogItem.findMany({
      where: {
        id: { in: ids },
        houseId: house.id,
        archivedAt: null,
        available: true,
      },
    });
    const byId = new Map(items.map((i) => [i.id, i]));
    const lines = dto.lines.map((l) => {
      const item = byId.get(l.catalogItemId);
      if (!item) {
        throw new BadRequestException('An item in this order is unavailable.');
      }
      if (!Number.isInteger(l.quantity) || l.quantity < 1) {
        throw new BadRequestException(
          'Quantity must be a positive whole number.',
        );
      }
      const lineTotal = item.price.times(l.quantity);
      return {
        catalogItemId: item.id,
        nameSnapshot: item.name,
        unitPriceSnapshot: item.price,
        quantity: l.quantity,
        lineTotal,
      };
    });

    const order = await this.prisma.order.create({
      data: { tenancyId, note: dto.note, lines: { create: lines } },
      include: { lines: true },
    });

    await this.notifyOwner(house.ownerId, order.id, lines);
    return order;
  }

  async confirm(ownerId: string, orderId: string) {
    const order = await this.assertOwnedOrder(ownerId, orderId);
    if (order.status !== OrderStatus.PENDING) {
      throw new ConflictException(
        `Only a pending order can be confirmed (was ${order.status}).`,
      );
    }
    const total = order.lines.reduce(
      (acc, l) => acc.plus(l.lineTotal),
      new Prisma.Decimal(0),
    );
    const description = `Order — ${order.lines.length} item(s)`;
    return this.prisma.$transaction(async (tx) => {
      const bill = await this.bills.createOrderBill(
        order.tenancyId,
        orderId,
        description,
        total,
        tx,
      );
      const updated = await tx.order.update({
        where: { id: orderId },
        data: { status: OrderStatus.CONFIRMED },
        include: { lines: true },
      });
      if (order.tenancy.userId) {
        await this.notifications.create({
          userId: order.tenancy.userId,
          type: NotificationType.ORDER_CONFIRMED,
          title: 'Order confirmed',
          body: `Your order was confirmed — ₱${total.toFixed(2)} is now due.`,
          payload: { orderId, billId: bill.id },
        });
      }
      return updated;
    });
  }

  async decline(ownerId: string, orderId: string, reason?: string) {
    const order = await this.assertOwnedOrder(ownerId, orderId);
    if (order.status !== OrderStatus.PENDING) {
      throw new ConflictException(
        `Only a pending order can be declined (was ${order.status}).`,
      );
    }
    const updated = await this.prisma.order.update({
      where: { id: orderId },
      data: { status: OrderStatus.DECLINED, declineReason: reason },
      include: { lines: true },
    });
    if (order.tenancy.userId) {
      await this.notifications.create({
        userId: order.tenancy.userId,
        type: NotificationType.ORDER_DECLINED,
        title: 'Order declined',
        body: reason
          ? `Your order was declined: ${reason}`
          : 'Your order was declined.',
        payload: { orderId },
      });
    }
    return updated;
  }

  private async notifyOwner(
    ownerId: string,
    orderId: string,
    lines: { quantity: number; nameSnapshot: string }[],
  ) {
    const summary = lines
      .map((l) => `${l.quantity}× ${l.nameSnapshot}`)
      .join(', ');
    await this.notifications.create({
      userId: ownerId,
      type: NotificationType.ORDER_PLACED,
      title: 'New order',
      body: `A tenant placed an order: ${summary}`,
      payload: { orderId },
    });
  }

  async fulfill(ownerId: string, orderId: string) {
    const order = await this.assertOwnedOrder(ownerId, orderId);
    if (order.status !== OrderStatus.CONFIRMED) {
      throw new ConflictException(
        `Only a confirmed order can be fulfilled (was ${order.status}).`,
      );
    }
    const updated = await this.prisma.order.update({
      where: { id: orderId },
      data: { status: OrderStatus.FULFILLED },
      include: { lines: true },
    });
    if (order.tenancy.userId) {
      await this.notifications.create({
        userId: order.tenancy.userId,
        type: NotificationType.ORDER_FULFILLED,
        title: 'Order delivered',
        body: 'Your order was marked as delivered.',
        payload: { orderId },
      });
    }
    return updated;
  }

  async cancel(user: AuthUser, orderId: string) {
    const order = await this.prisma.order.findFirst({
      where: { id: orderId },
      include: {
        bill: { select: { id: true } },
        tenancy: {
          select: {
            userId: true,
            room: { select: { house: { select: { ownerId: true } } } },
          },
        },
      },
    });
    if (!order) throw new NotFoundException('Order not found');
    const isOwner =
      user.role === Role.OWNER && order.tenancy.room.house.ownerId === user.id;
    const isTenant =
      user.role === Role.TENANT && order.tenancy.userId === user.id;
    if (!isOwner && !isTenant) throw new NotFoundException('Order not found');

    if (order.status === OrderStatus.PENDING) {
      // Either party may cancel a still-pending order; no bill exists yet.
      return this.prisma.order.update({
        where: { id: orderId },
        data: { status: OrderStatus.CANCELLED },
        include: { lines: true },
      });
    }

    if (order.status === OrderStatus.CONFIRMED && isOwner) {
      // Owner cancels after confirmation → void the linked bill and flip the
      // order in ONE transaction (mirrors confirm + createOrderBill): a crash
      // between the two must not leave a voided bill on a live order.
      return this.prisma.$transaction(async (tx) => {
        if (order.bill) {
          const voidDto: VoidBillDto = { reason: 'Order cancelled by owner' };
          await this.bills.voidBill(user.id, order.bill.id, voidDto, tx);
        }
        return tx.order.update({
          where: { id: orderId },
          data: { status: OrderStatus.CANCELLED },
          include: { lines: true },
        });
      });
    }

    throw new ConflictException(
      `This order cannot be cancelled in its current state (${order.status}).`,
    );
  }

  /**
   * Owner: orders for one of their houses, newest first and cursor-paginated
   * (the payments envelope: `{ items, nextCursor }`), with lines + bill id.
   * `(createdAt desc, id desc)` keeps the cursor stable when timestamps tie.
   */
  async listForHouse(
    ownerId: string,
    houseId: string,
    query: CursorPageQueryDto = {},
  ) {
    const limit = clampPageSize(query.limit);
    const rows = await this.prisma.order.findMany({
      where: { tenancy: { room: { house: { id: houseId, ownerId } } } },
      orderBy: [{ createdAt: 'desc' }, { id: 'desc' }],
      // Over-fetch one row to detect whether a further page exists.
      take: limit + 1,
      ...(query.cursor ? { cursor: { id: query.cursor }, skip: 1 } : {}),
      include: { lines: true, bill: { select: { id: true } } },
    });
    return toCursorPage(rows, limit);
  }

  /**
   * Tenant: their own orders for a tenancy, newest first and cursor-paginated,
   * with lines + bill id (for the Pay deep-link). Same envelope as the owner
   * list.
   */
  async listForTenancy(
    user: AuthUser,
    tenancyId: string,
    query: CursorPageQueryDto = {},
  ) {
    const tenancy = await this.prisma.tenancy.findFirst({
      where: { id: tenancyId, userId: user.id },
      select: { id: true },
    });
    if (!tenancy) throw new NotFoundException('Tenancy not found');
    const limit = clampPageSize(query.limit);
    const rows = await this.prisma.order.findMany({
      where: { tenancyId },
      orderBy: [{ createdAt: 'desc' }, { id: 'desc' }],
      take: limit + 1,
      ...(query.cursor ? { cursor: { id: query.cursor }, skip: 1 } : {}),
      include: { lines: true, bill: { select: { id: true } } },
    });
    return toCursorPage(rows, limit);
  }

  /** Loads an order the owner owns (via house), with lines + tenant user id. */
  private async assertOwnedOrder(ownerId: string, orderId: string) {
    const order = await this.prisma.order.findFirst({
      where: { id: orderId, tenancy: { room: { house: { ownerId } } } },
      include: { lines: true, tenancy: { select: { userId: true } } },
    });
    if (!order) throw new NotFoundException('Order not found');
    return order;
  }
}
