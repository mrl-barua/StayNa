import { Module } from '@nestjs/common';
import { MonthlyReportEmailCron } from './monthly-report-email.cron';
import { ReportsController } from './reports.controller';
import { ReportsService } from './reports.service';

@Module({
  controllers: [ReportsController],
  // EmailDriver (injected by MonthlyReportEmailCron) comes from the global
  // NotificationsModule — no import needed here.
  providers: [ReportsService, MonthlyReportEmailCron],
})
export class ReportsModule {}
