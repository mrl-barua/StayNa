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
import { NotificationsService } from '../notifications/notifications.service';
import { NotificationType } from '../notifications/notification-types';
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
