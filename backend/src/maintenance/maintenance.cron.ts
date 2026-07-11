import { Injectable, Logger } from '@nestjs/common';
import { Cron } from '@nestjs/schedule';
import { manilaToday } from '../bills/manila-date';
import { withCronLock } from '../common/cron-lock';
import { PrismaService } from '../prisma/prisma.service';
import { SubscriptionService } from '../subscription/subscription.service';

const DAY_MS = 24 * 60 * 60 * 1000;

/**
 * Retention windows. Deliberately conservative — every table here is
 * append-heavy and unbounded without cleanup, but nothing user-visible may
 * disappear "too soon":
 * - expired refresh tokens are dead weight the moment they expire;
 * - used/expired invite codes are kept a grace period so an owner can still
 *   see what a recent code did (the app surfaces them in the invites list);
 * - READ notifications only (unread ones stay until the user sees them);
 * - device tokens untouched for ~6 months belong to uninstalled/retired
 *   devices — FCM would bounce them anyway.
 */
export const INVITE_CODE_GRACE_DAYS = 30;
export const READ_NOTIFICATION_RETENTION_DAYS = 90;
export const DEVICE_TOKEN_STALE_DAYS = 180;
/// One-time 6-digit codes (password reset, email verification) expire after
/// 15 minutes; keep the dead rows a day for support/debugging, then purge.
export const ONE_TIME_CODE_RETENTION_DAYS = 1;

/**
 * Daily retention/cleanup for tables that only ever grow. Deletes are
 * re-runnable (pure time-window predicates) and advisory-locked so a second
 * API instance skips instead of double-running.
 */
@Injectable()
export class MaintenanceCron {
  private readonly logger = new Logger(MaintenanceCron.name);

  constructor(
    private readonly prisma: PrismaService,
    private readonly subscription: SubscriptionService,
  ) {}

  // 04:00 Manila — after the money crons (02:00 rent, 03:00 reminders).
  @Cron('0 4 * * *', { timeZone: 'Asia/Manila' })
  async cleanup() {
    await withCronLock(this.prisma, 'maintenance-retention', () =>
      this.runCleanup(),
    );
  }

  private async runCleanup() {
    const now = new Date();
    const daysAgo = (days: number) => new Date(now.getTime() - days * DAY_MS);

    // Refresh tokens are useless past expiresAt (auth already rejects them).
    const refreshTokens = await this.prisma.refreshToken.deleteMany({
      where: { expiresAt: { lt: now } },
    });

    // Invite codes: used ones a grace period after use; never-used ones a
    // grace period after they expired. Active (unused, unexpired) codes are
    // untouchable by construction.
    const inviteCutoff = daysAgo(INVITE_CODE_GRACE_DAYS);
    const inviteCodes = await this.prisma.inviteCode.deleteMany({
      where: {
        OR: [
          { usedAt: { lt: inviteCutoff } },
          { usedAt: null, expiresAt: { lt: inviteCutoff } },
        ],
      },
    });

    // Only READ notifications age out; unread ones wait for the user
    // indefinitely. (Reminder dedup lives in ReminderLog, not here, so this
    // can never cause a re-send.)
    const notifications = await this.prisma.notification.deleteMany({
      where: { readAt: { lt: daysAgo(READ_NOTIFICATION_RETENTION_DAYS) } },
    });

    // updatedAt bumps on every re-register, so "not updated in 180 days"
    // means the device hasn't checked in since.
    const deviceTokens = await this.prisma.deviceToken.deleteMany({
      where: { updatedAt: { lt: daysAgo(DEVICE_TOKEN_STALE_DAYS) } },
    });

    // One-time codes are unusable past expiresAt (auth rejects them); used
    // rows are covered too, since usedAt always precedes expiry.
    const codeCutoff = { expiresAt: { lt: daysAgo(ONE_TIME_CODE_RETENTION_DAYS) } };
    const resetCodes = await this.prisma.passwordResetCode.deleteMany({
      where: codeCutoff,
    });
    const verifyCodes = await this.prisma.emailVerificationCode.deleteMany({
      where: codeCutoff,
    });

    this.logger.log(
      `Retention cleanup: deleted ${refreshTokens.count} refresh token(s), ` +
        `${inviteCodes.count} invite code(s), ${notifications.count} ` +
        `notification(s), ${deviceTokens.count} device token(s), ` +
        `${resetCodes.count} reset code(s), ${verifyCodes.count} verification code(s)`,
    );

    await this.runAutoDowngrades();
  }

  /**
   * Cancelled subscriptions whose paid-through has lapsed (or was never set)
   * drop to FREE today, then get auto-locked back within the FREE caps.
   * SubscriptionService.autoDowngradeOwner does the tier reset + lock +
   * audit + owner notification per owner; this just finds who's due.
   */
  private async runAutoDowngrades() {
    const owners = await this.prisma.user.findMany({
      where: {
        subscriptionCancelledAt: { not: null },
        OR: [{ tierPaidThru: null }, { tierPaidThru: { lt: manilaToday() } }],
      },
      select: { id: true },
    });
    for (const owner of owners) {
      await this.subscription.autoDowngradeOwner(owner.id);
    }
    this.logger.log(
      `Auto-downgrade: processed ${owners.length} lapsed cancelled subscription(s)`,
    );
  }
}
