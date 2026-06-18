import { Injectable, Logger } from '@nestjs/common';
import { Notification } from '@prisma/client';
import { PrismaService } from '../prisma/prisma.service';
import { EmailDriver } from './delivery/email.driver';
import { PushDriver } from './delivery/push.driver';

/**
 * Fans a freshly-created notification out to the recipient's channels: FCM push
 * to every registered device, falling back to email when the user has no device
 * registered. Best-effort and self-contained — it swallows and logs its own
 * errors so a delivery failure never breaks the request that triggered it. Both
 * channels are env-gated and no-op until credentials are configured, so this is
 * safe to ship dark and activate later.
 */
@Injectable()
export class NotificationDeliveryService {
  private readonly logger = new Logger(NotificationDeliveryService.name);

  constructor(
    private readonly prisma: PrismaService,
    private readonly push: PushDriver,
    private readonly email: EmailDriver,
  ) {}

  async dispatch(notification: Notification): Promise<void> {
    if (!this.push.enabled && !this.email.enabled) return; // nothing wired up
    try {
      const tokens = await this.prisma.deviceToken.findMany({
        where: { userId: notification.userId },
        select: { token: true },
      });

      if (tokens.length > 0 && this.push.enabled) {
        const dead = await this.push.send(
          tokens.map((t) => t.token),
          {
            title: notification.title,
            body: notification.body,
            data: this.toStringData(notification),
          },
        );
        if (dead.length > 0) {
          await this.prisma.deviceToken.deleteMany({
            where: { token: { in: dead } },
          });
        }
        return;
      }

      // No registered device → fall back to email if configured.
      if (this.email.enabled) {
        const user = await this.prisma.user.findUnique({
          where: { id: notification.userId },
          select: { email: true },
        });
        if (user?.email) {
          await this.email.send(user.email, {
            subject: notification.title,
            text: notification.body,
          });
        }
      }
    } catch (e) {
      this.logger.error(
        `Delivery failed for notification ${notification.id}: ${(e as Error).message}`,
      );
    }
  }

  /** FCM data values must be strings; flatten the JSON payload for deep-links. */
  private toStringData(n: Notification): Record<string, string> {
    const data: Record<string, string> = {
      type: n.type,
      notificationId: n.id,
    };
    if (n.payload && typeof n.payload === 'object') {
      for (const [k, v] of Object.entries(
        n.payload as Record<string, unknown>,
      )) {
        data[k] = String(v);
      }
    }
    return data;
  }
}
