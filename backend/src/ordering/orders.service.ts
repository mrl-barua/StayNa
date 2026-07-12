import {
  BadRequestException,
  ConflictException,
  ForbiddenException,
  Injectable,
  NotFoundException,
} from '@nestjs/common';
import {
  OrderSlot,
  OrderStatus,
  PaymentStatus,
  Prisma,
  Role,
  TenancyStatus,
} from '@prisma/client';
import type { AuthUser } from '../common/decorators/current-user.decorator';
import { appendAudit, OwnerAuditAction } from '../common/audit';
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
import { effectivePrice } from './catalog-pricing';

interface PlaceOrderInput {
  lines: { catalogItemId: string; quantity: number }[];
  note?: string;
  requestedSlot?: OrderSlot;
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
    // archived, unavailable, or from another house. Snapshot name + the price
    // in effect right now (promo or regular) so a promo expiring between
    // place and confirm never changes what was already billed.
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
      const unitPrice = effectivePrice(item);
      const lineTotal = unitPrice.times(l.quantity);
      return {
        catalogItemId: item.id,
        nameSnapshot: item.name,
        unitPriceSnapshot: unitPrice,
        quantity: l.quantity,
        lineTotal,
      };
    });

    // Reserve stock and create the order atomically: each tracked item is
    // decremented via a conditional `updateMany` (count 0 == insufficient
    // stock, race-safe under concurrent orders); untracked items
    // (stockCount null) are never checked or touched. A rollback of the whole
    // transaction on a 409 undoes any earlier decrements in this same order.
    const order = await this.prisma.$transaction(async (tx) => {
      for (const line of lines) {
        const item = byId.get(line.catalogItemId)!;
        if (item.stockCount === null) continue;
        const { count } = await tx.catalogItem.updateMany({
          where: { id: item.id, stockCount: { gte: line.quantity } },
          data: { stockCount: { decrement: line.quantity } },
        });
        if (count === 0) {
          throw new ConflictException(
            `Not enough stock for "${item.name}".`,
          );
        }
      }
      return tx.order.create({
        data: {
          tenancyId,
          note: dto.note,
          requestedSlot: dto.requestedSlot,
          lines: { create: lines },
        },
        include: { lines: true },
      });
    });

    await this.notifyOwner(house.ownerId, order.id, lines);
    return order;
  }

  /**
   * Restore stock for tracked catalog items after a tenant cancel, owner
   * reject/cancel, or refund. Only items still tracking stock (`stockCount`
   * not null) are touched — an item the owner has since made untracked, or
   * one that no longer resolves (catalogItemId null, e.g. archived +
   * disassociated), is silently skipped, mirroring the reserve-on-place guard.
   */
  private async restockLines(
    tx: Prisma.TransactionClient,
    lines: { catalogItemId: string | null; quantity: number }[],
  ) {
    for (const line of lines) {
      if (!line.catalogItemId) continue;
      await tx.catalogItem.updateMany({
        where: { id: line.catalogItemId, stockCount: { not: null } },
        data: { stockCount: { increment: line.quantity } },
      });
    }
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
    // Conditional transition + restock share one transaction: a race that
    // loses the PENDING → DECLINED flip must not restock twice (or at all).
    const updated = await this.prisma.$transaction(async (tx) => {
      const { count } = await tx.order.updateMany({
        where: { id: orderId, status: OrderStatus.PENDING },
        data: { status: OrderStatus.DECLINED, declineReason: reason },
      });
      if (count === 0) {
        throw new ConflictException('This order has already been decided.');
      }
      await this.restockLines(tx, order.lines);
      return tx.order.findUniqueOrThrow({
        where: { id: orderId },
        include: { lines: true },
      });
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
        lines: true,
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
      // Conditional transition + restock share one transaction: a race that
      // loses the PENDING → CANCELLED flip must not restock twice (or at all).
      return this.prisma.$transaction(async (tx) => {
        const { count } = await tx.order.updateMany({
          where: { id: orderId, status: OrderStatus.PENDING },
          data: { status: OrderStatus.CANCELLED },
        });
        if (count === 0) {
          throw new ConflictException('This order has already been decided.');
        }
        await this.restockLines(tx, order.lines);
        return tx.order.findUniqueOrThrow({
          where: { id: orderId },
          include: { lines: true },
        });
      });
    }

    if (order.status === OrderStatus.CONFIRMED && isOwner) {
      // Owner cancels after confirmation → void the linked bill, restock, and
      // flip the order in ONE transaction (mirrors confirm + createOrderBill):
      // a crash partway through must not leave a voided bill or restocked
      // stock on a live order.
      return this.prisma.$transaction(async (tx) => {
        const { count } = await tx.order.updateMany({
          where: { id: orderId, status: OrderStatus.CONFIRMED },
          data: { status: OrderStatus.CANCELLED },
        });
        if (count === 0) {
          throw new ConflictException('This order has already been decided.');
        }
        if (order.bill) {
          const voidDto: VoidBillDto = { reason: 'Order cancelled by owner' };
          await this.bills.voidBill(user.id, order.bill.id, voidDto, tx);
        }
        await this.restockLines(tx, order.lines);
        return tx.order.findUniqueOrThrow({
          where: { id: orderId },
          include: { lines: true },
        });
      });
    }

    throw new ConflictException(
      `This order cannot be cancelled in its current state (${order.status}).`,
    );
  }

  /**
   * Owner refunds a CONFIRMED order (new terminal state). Void the linked
   * ORDER bill only when it isn't already fully paid — a fully paid bill
   * stays live so its ledger history and payment receipts remain reachable;
   * either way, any ACCEPTED payment money already on the bill is left
   * untouched (no payment rows are modeled as reversed) and its total is
   * reported back as `refundDue`, both in the response and the audit trail,
   * mirroring the deposit-settlement remainder-is-refund-due precedent.
   * Restocks tracked items and notifies the tenant.
   */
  async refund(ownerId: string, orderId: string) {
    const order = await this.prisma.order.findFirst({
      where: { id: orderId, tenancy: { room: { house: { ownerId } } } },
      include: {
        lines: true,
        tenancy: { select: { userId: true } },
        bill: {
          select: {
            id: true,
            amount: true,
            voidedAt: true,
            payments: {
              where: { status: PaymentStatus.ACCEPTED },
              select: { amount: true },
            },
          },
        },
      },
    });
    if (!order) throw new NotFoundException('Order not found');
    if (order.status === OrderStatus.PENDING) {
      throw new ConflictException(
        'A pending order cannot be refunded — cancel or decline it instead.',
      );
    }
    if (order.status !== OrderStatus.CONFIRMED) {
      throw new ConflictException(
        `Only a confirmed order can be refunded (was ${order.status}).`,
      );
    }

    const acceptedTotal = (order.bill?.payments ?? []).reduce(
      (acc, p) => acc.add(p.amount),
      new Prisma.Decimal(0),
    );
    const fullyPaid =
      order.bill != null && acceptedTotal.gte(order.bill.amount);
    const refundDue = acceptedTotal.toFixed(2);

    const updated = await this.prisma.$transaction(async (tx) => {
      const { count } = await tx.order.updateMany({
        where: { id: orderId, status: OrderStatus.CONFIRMED },
        data: { status: OrderStatus.REFUNDED },
      });
      if (count === 0) {
        throw new ConflictException('This order has already been decided.');
      }
      if (order.bill && !order.bill.voidedAt && !fullyPaid) {
        await this.bills.voidBill(
          ownerId,
          order.bill.id,
          { reason: 'Order refunded' },
          tx,
        );
      }
      await appendAudit(tx, {
        actorId: ownerId,
        action: OwnerAuditAction.REFUND_ORDER,
        targetType: 'Order',
        targetId: orderId,
        metadata: { billId: order.bill?.id ?? null, refundDue },
      });
      await this.restockLines(tx, order.lines);
      return tx.order.findUniqueOrThrow({
        where: { id: orderId },
        include: { lines: true },
      });
    });

    if (order.tenancy.userId) {
      await this.notifications.create({
        userId: order.tenancy.userId,
        type: NotificationType.ORDER_REFUNDED,
        title: 'Order refunded',
        body:
          acceptedTotal.gt(0)
            ? `Your order was refunded. ₱${refundDue} is due back to you.`
            : 'Your order was refunded.',
        payload: { orderId, refundDue },
      });
    }

    return { ...updated, refundDue };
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
