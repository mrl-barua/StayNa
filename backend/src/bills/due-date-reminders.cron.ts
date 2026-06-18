import { Injectable, Logger, OnApplicationBootstrap } from '@nestjs/common';
import { Cron } from '@nestjs/schedule';
import { TenancyStatus } from '@prisma/client';
import { NotificationType } from '../notifications/notification-types';
import { NotificationsService } from '../notifications/notifications.service';
import { PrismaService } from '../prisma/prisma.service';
import { withDerivedStatus } from './bill-status';
import { manilaToday } from './manila-date';

const DAY_MS = 24 * 60 * 60 * 1000;

/** A reminder fires this many days before the due date ("due soon"). */
const REMINDER_LEAD_DAYS = 3;

type Reminder = { type: NotificationType; title: string; body: string };

/**
 * Daily due-date reminders (DESIGN.md "Notifications"): one BILL_DUE_SOON a few
 * days out, one BILL_DUE_TODAY on the day, one BILL_OVERDUE once it lapses.
 * Idempotent — each (bill, type) pair is created at most once, so re-runs and
 * the bootstrap catch-up never duplicate. Only registered, non-archived
 * tenants with a still-unpaid bill are notified. ⚠️ Known v1 limitation: these
 * land in-app only, surfaced when the app is next opened (FCM is phase-2).
 */
@Injectable()
export class DueDateRemindersCron implements OnApplicationBootstrap {
  private readonly logger = new Logger(DueDateRemindersCron.name);

  constructor(
    private readonly prisma: PrismaService,
    private readonly notifications: NotificationsService,
  ) {}

  /** Catch up after downtime — creation is idempotent (dedup by bill+type). */
  onApplicationBootstrap() {
    void this.sendDueDateReminders().catch((error: Error) =>
      this.logger.error(`Due-date reminders failed: ${error.message}`),
    );
  }

  // Runs after rent generation (02:00) so the day's new bills are included.
  @Cron('0 3 * * *', { timeZone: 'Asia/Manila' })
  async sendDueDateReminders() {
    const today = manilaToday();
    const bills = await this.prisma.bill.findMany({
      where: {
        voidedAt: null,
        tenancy: {
          status: { not: TenancyStatus.ARCHIVED },
          userId: { not: null },
        },
      },
      include: {
        payments: { select: { amount: true, status: true } },
        tenancy: { select: { userId: true } },
      },
    });

    let created = 0;
    for (const bill of bills) {
      const userId = bill.tenancy.userId;
      if (!userId) continue;

      const { status } = withDerivedStatus(bill, today);
      if (status === 'PAID') continue;

      const days = Math.round(
        (bill.dueDate.getTime() - today.getTime()) / DAY_MS,
      );
      const reminder = this.reminderFor(bill.description, days);
      if (!reminder) continue;

      // Dedup: one notification per (bill, type) ever.
      const exists = await this.prisma.notification.findFirst({
        where: {
          userId,
          type: reminder.type,
          payload: { path: ['billId'], equals: bill.id },
        },
        select: { id: true },
      });
      if (exists) continue;

      await this.notifications.create({
        userId,
        type: reminder.type,
        title: reminder.title,
        body: reminder.body,
        payload: { billId: bill.id },
      });
      created++;
    }
    if (created > 0) this.logger.log(`Sent ${created} due-date reminder(s)`);
  }

  private reminderFor(description: string, days: number): Reminder | null {
    if (days < 0) {
      const overdueBy = -days;
      return {
        type: NotificationType.BILL_OVERDUE,
        title: 'Payment overdue',
        body: `"${description}" is overdue by ${overdueBy} day${overdueBy === 1 ? '' : 's'}`,
      };
    }
    if (days === 0) {
      return {
        type: NotificationType.BILL_DUE_TODAY,
        title: 'Payment due today',
        body: `"${description}" is due today`,
      };
    }
    if (days <= REMINDER_LEAD_DAYS) {
      return {
        type: NotificationType.BILL_DUE_SOON,
        title: 'Payment due soon',
        body: `"${description}" is due in ${days} day${days === 1 ? '' : 's'}`,
      };
    }
    return null;
  }
}
