import { Injectable, Logger, OnApplicationBootstrap } from '@nestjs/common';
import { Cron } from '@nestjs/schedule';
import { Prisma, TenancyStatus } from '@prisma/client';
import { withCronLock } from '../common/cron-lock';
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
 * Idempotent — each (bill, type) pair is sent at most once, enforced by the
 * ReminderLog compound unique: the log row is inserted BEFORE the notification
 * and a unique violation means "already sent" (by this run, a re-run, the
 * bootstrap catch-up or another instance), so duplicates are impossible even
 * under races and dismissed notifications never re-trigger. Only registered,
 * non-archived tenants with a still-unpaid bill are notified. ⚠️ Known v1
 * limitation: these land in-app only, surfaced when the app is next opened
 * (FCM is phase-2).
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
  // Advisory-locked: with several API instances exactly one runs, the rest skip.
  @Cron('0 3 * * *', { timeZone: 'Asia/Manila' })
  async sendDueDateReminders() {
    await withCronLock(this.prisma, 'due-date-reminders', () =>
      this.runReminders(),
    );
  }

  private async runReminders() {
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

      // Dedup: claim the (bill, type) slot first; the unique index arbitrates.
      if (!(await this.claimReminderSlot(bill.id, reminder.type))) continue;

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

  /**
   * Inserts the ReminderLog row for (billId, type). True = we own the send;
   * false = a P2002 unique violation, i.e. this reminder already went out.
   */
  private async claimReminderSlot(
    billId: string,
    type: NotificationType,
  ): Promise<boolean> {
    try {
      await this.prisma.reminderLog.create({ data: { billId, type } });
      return true;
    } catch (e) {
      if (
        e instanceof Prisma.PrismaClientKnownRequestError &&
        e.code === 'P2002'
      ) {
        return false; // already sent (earlier run or concurrent instance)
      }
      throw e;
    }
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
