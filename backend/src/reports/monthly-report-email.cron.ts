import { Injectable, Logger } from '@nestjs/common';
import { Cron } from '@nestjs/schedule';
import { Role, Tier } from '@prisma/client';
import { manilaToday } from '../bills/manila-date';
import { withCronLock } from '../common/cron-lock';
import { EmailDriver } from '../notifications/delivery/email.driver';
import { PrismaService } from '../prisma/prisma.service';
import { renderArrearsXlsx, renderRevenueXlsx } from './reports-xlsx';
import { ReportsService } from './reports.service';

const MONTHS = [
  'January',
  'February',
  'March',
  'April',
  'May',
  'June',
  'July',
  'August',
  'September',
  'October',
  'November',
  'December',
];

const ymd = (d: Date) => d.toISOString().slice(0, 10);

interface PriorMonth {
  from: string;
  to: string;
  label: string;
}

/**
 * Monthly opt-in report emails: on the 1st of each month, mails every
 * opted-in (`User.monthlyReportEmails`), active, PRO-tier owner the prior
 * calendar month's revenue XLSX plus their current arrears XLSX — the exact
 * files `GET /reports/revenue.xlsx` and `GET /reports/arrears.xlsx` would
 * produce, reusing ReportsService.revenue()/arrears() (which already apply
 * the PRO gate) and reports-xlsx's renderers, so this can never drift from
 * what the report screens show.
 *
 * SMTP-unconfigured is a logged no-op, never a crash. Each owner is sent
 * independently — one failure is logged and the batch continues.
 */
@Injectable()
export class MonthlyReportEmailCron {
  private readonly logger = new Logger(MonthlyReportEmailCron.name);

  constructor(
    private readonly prisma: PrismaService,
    private readonly reports: ReportsService,
    private readonly email: EmailDriver,
  ) {}

  // 05:30 Manila on the 1st — after the day's other crons (02:00 rent,
  // 02:30 templates, 03:00 reminders, 04:00 maintenance, 04:30 upload-gc).
  @Cron('30 5 1 * *', { timeZone: 'Asia/Manila' })
  async sendMonthlyReports() {
    await withCronLock(this.prisma, 'monthly-report-emails', () => this.run());
  }

  private async run() {
    if (!this.email.enabled) {
      this.logger.log('Skipping monthly report emails — SMTP not configured');
      return;
    }

    const priorMonth = this.priorMonthRange();
    const owners = await this.prisma.user.findMany({
      where: {
        role: Role.OWNER,
        active: true,
        monthlyReportEmails: true,
        // Same gate ReportsService.revenue()/arrears() enforce — matching it
        // here means we never even try an owner who'd just get a 403.
        tier: Tier.PRO,
      },
      select: { id: true, email: true, name: true },
    });

    let sent = 0;
    for (const owner of owners) {
      try {
        await this.sendToOwner(owner, priorMonth);
        sent++;
      } catch (e) {
        this.logger.error(
          `Monthly report email failed for owner ${owner.id}: ${(e as Error).message}`,
        );
      }
    }
    this.logger.log(
      `Monthly report emails: sent ${sent}/${owners.length} owner(s) for ${priorMonth.label}`,
    );
  }

  /** The prior calendar month's whole-month YYYY-MM-DD range + display label, in Manila time. */
  private priorMonthRange(): PriorMonth {
    const today = manilaToday();
    const thisMonthStart = new Date(
      Date.UTC(today.getUTCFullYear(), today.getUTCMonth(), 1),
    );
    const priorMonthStart = new Date(
      Date.UTC(thisMonthStart.getUTCFullYear(), thisMonthStart.getUTCMonth() - 1, 1),
    );
    const priorMonthEnd = new Date(thisMonthStart.getTime() - 86_400_000);
    return {
      from: ymd(priorMonthStart),
      to: ymd(priorMonthEnd),
      label: `${MONTHS[priorMonthStart.getUTCMonth()]} ${priorMonthStart.getUTCFullYear()}`,
    };
  }

  private async sendToOwner(
    owner: { id: string; email: string; name: string },
    priorMonth: PriorMonth,
  ) {
    const [revenue, arrears] = await Promise.all([
      this.reports.revenue(owner.id, { from: priorMonth.from, to: priorMonth.to }),
      this.reports.arrears(owner.id),
    ]);
    const [revenueBuf, arrearsBuf] = await Promise.all([
      renderRevenueXlsx(revenue),
      renderArrearsXlsx(arrears),
    ]);
    const today = ymd(manilaToday());

    await this.email.send(owner.email, {
      subject: `Your StayNa reports for ${priorMonth.label}`,
      text:
        `Hi ${owner.name},\n\n` +
        `Attached are your StayNa reports:\n` +
        `- Revenue report for ${priorMonth.label}\n` +
        `- Current arrears aging (as of ${today})\n\n` +
        `You can turn these monthly emails off any time from the revenue ` +
        `report screen in the app.\n\n` +
        `— StayNa`,
      attachments: [
        {
          filename: `revenue-${priorMonth.from}-to-${priorMonth.to}.xlsx`,
          content: revenueBuf,
        },
        { filename: `arrears-aging-${today}.xlsx`, content: arrearsBuf },
      ],
    });
  }
}
