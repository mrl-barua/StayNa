import { Injectable, NotFoundException } from '@nestjs/common';
import { Prisma } from '@prisma/client';
import { clampPageSize, toCursorPage } from '../common/pagination';
import { PrismaService } from '../prisma/prisma.service';
import { NotificationDeliveryService } from './notification-delivery.service';
import { NotificationType } from './notification-types';
import { ListNotificationsQueryDto } from './dto/notifications.dto';

@Injectable()
export class NotificationsService {
  constructor(
    private readonly prisma: PrismaService,
    private readonly delivery: NotificationDeliveryService,
  ) {}

  /**
   * Persist a notification — the in-app row every client reads — and fan it out
   * to the recipient's push/email channels (best-effort, env-gated). This is the
   * single choke point every emit site routes through, so `type` is a checked
   * {@link NotificationType} rather than a magic string.
   */
  async create(input: {
    userId: string;
    type: NotificationType;
    title: string;
    body: string;
    payload?: Prisma.InputJsonValue;
  }) {
    const notification = await this.prisma.notification.create({
      data: {
        userId: input.userId,
        type: input.type,
        title: input.title,
        body: input.body,
        payload: input.payload,
      },
    });
    // Fire-and-forget fan-out to push/email; never blocks or fails the caller.
    void this.delivery.dispatch(notification);
    return notification;
  }

  /**
   * Register a device's push token to the current user. Idempotent for the
   * same user (re-registering just refreshes the platform). A token already
   * registered to a DIFFERENT user is treated as a device handoff (shared
   * device: user A logs out, user B logs in — FCM keeps the same token): the
   * previous owner's row is deleted outright and a fresh row is created for
   * the caller, so nothing from the old registration carries over. Combined
   * with the endpoint throttle, a leaked token string can't be silently
   * re-pointed en masse to hijack/DoS push routing.
   */
  async registerDevice(userId: string, token: string, platform: string) {
    const existing = await this.prisma.deviceToken.findUnique({
      where: { token },
      select: { id: true, userId: true },
    });
    if (existing && existing.userId !== userId) {
      // Handoff: drop the previous owner's registration entirely (fresh id +
      // createdAt for the new owner, no stale row left routing to user A).
      await this.prisma.deviceToken.deleteMany({ where: { token } });
    }
    await this.prisma.deviceToken.upsert({
      where: { token },
      create: { userId, token, platform },
      // Same-user refresh (or a create/create race after the handoff delete):
      // scoped to the caller's own registration, never a cross-user re-point.
      update: { userId, platform },
    });
    return { registered: true };
  }

  /** Drop a device token (on logout / unregister). */
  async unregisterDevice(userId: string, token: string) {
    await this.prisma.deviceToken.deleteMany({ where: { token, userId } });
    return { unregistered: true };
  }

  /**
   * The user's own notifications, newest first and cursor-paginated (the
   * payments-list envelope: `{ items, nextCursor }`, `nextCursor` null on the
   * last page). Ordering is `(createdAt desc, id desc)` so the cursor (a
   * notification id) is stable even when timestamps tie. The optional
   * `unread` filter composes with the pagination.
   */
  async list(userId: string, query: ListNotificationsQueryDto = {}) {
    const limit = clampPageSize(query.limit);
    const rows = await this.prisma.notification.findMany({
      where: { userId, ...(query.unread ? { readAt: null } : {}) },
      orderBy: [{ createdAt: 'desc' }, { id: 'desc' }],
      // Over-fetch one row to detect whether a further page exists.
      take: limit + 1,
      ...(query.cursor ? { cursor: { id: query.cursor }, skip: 1 } : {}),
    });
    return toCursorPage(rows, limit);
  }

  /** Unread badge count for the nav bar / bell. */
  async unreadCount(userId: string) {
    const count = await this.prisma.notification.count({
      where: { userId, readAt: null },
    });
    return { count };
  }

  /** Mark one notification read; the first read time is preserved. */
  async markRead(userId: string, id: string) {
    const existing = await this.prisma.notification.findFirst({
      where: { id, userId },
      select: { id: true, readAt: true },
    });
    if (!existing) throw new NotFoundException('Notification not found');
    return this.prisma.notification.update({
      where: { id },
      data: { readAt: existing.readAt ?? new Date() },
    });
  }

  /** Clear the badge in one shot. */
  async markAllRead(userId: string) {
    const result = await this.prisma.notification.updateMany({
      where: { userId, readAt: null },
      data: { readAt: new Date() },
    });
    return { updated: result.count };
  }

  /** Dismiss a notification (swipe-away). */
  async remove(userId: string, id: string) {
    const result = await this.prisma.notification.deleteMany({
      where: { id, userId },
    });
    if (result.count === 0)
      throw new NotFoundException('Notification not found');
    return { deleted: true };
  }
}
