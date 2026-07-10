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
 * safe to ship dark and activate later. Transient send errors are retried
 * in-process with a short bounded backoff (the caller fire-and-forgets
 * `dispatch`, so the waits never block a request); config absence is never
 * retried — a disabled channel short-circuits before any send.
 */
@Injectable()
export class NotificationDeliveryService {
  private readonly logger = new Logger(NotificationDeliveryService.name);

  /**
   * Backoff before the 2nd and 3rd send attempts (so 3 attempts total).
   * Instance fields rather than constants so tests can swap them out and
   * assert the schedule without actually sleeping.
   */
  retryDelaysMs: readonly number[] = [1_000, 5_000];
  sleep: (ms: number) => Promise<void> = (ms) =>
    new Promise((resolve) => setTimeout(resolve, ms));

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
        const sent = await this.sendWithRetry('push', notification, () =>
          this.push.send(
            tokens.map((t) => t.token),
            {
              title: notification.title,
              body: notification.body,
              data: this.toStringData(notification),
            },
          ),
        );
        if (sent.ok && sent.value.length > 0) {
          await this.prisma.deviceToken.deleteMany({
            where: { token: { in: sent.value } },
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
          const to = user.email;
          await this.sendWithRetry('email', notification, () =>
            this.email.send(to, {
              subject: notification.title,
              text: notification.body,
            }),
          );
        }
      }
    } catch (e) {
      this.logger.error(
        `Delivery failed for notification ${notification.id}: ${(e as Error).message}`,
      );
    }
  }

  /**
   * Run one channel's send with bounded retries (transient FCM/SMTP hiccups
   * only — the enabled/config gates are checked by the caller and never loop
   * here). Exhaustion logs the final failure with context and gives up; it
   * never throws, so a dead channel can't take down the rest of dispatch.
   */
  private async sendWithRetry<T>(
    channel: 'push' | 'email',
    notification: Notification,
    send: () => Promise<T>,
  ): Promise<{ ok: true; value: T } | { ok: false }> {
    const maxAttempts = this.retryDelaysMs.length + 1;
    for (let attempt = 1; attempt <= maxAttempts; attempt++) {
      try {
        return { ok: true, value: await send() };
      } catch (e) {
        const message = (e as Error).message;
        if (attempt < maxAttempts) {
          const delayMs = this.retryDelaysMs[attempt - 1];
          this.logger.warn(
            `${channel} delivery attempt ${attempt}/${maxAttempts} failed for notification ${notification.id}: ${message} — retrying in ${delayMs}ms`,
          );
          await this.sleep(delayMs);
        } else {
          this.logger.error(
            `${channel} delivery failed after ${maxAttempts} attempts for notification ${notification.id} (user ${notification.userId}, type ${notification.type}): ${message}`,
          );
        }
      }
    }
    return { ok: false };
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
