import { Module } from '@nestjs/common';
import { BillsController } from './bills.controller';
import { BillsService } from './bills.service';
import { DueDateRemindersCron } from './due-date-reminders.cron';
import { RentBillsCron } from './rent-bills.cron';

@Module({
  controllers: [BillsController],
  providers: [BillsService, RentBillsCron, DueDateRemindersCron],
})
export class BillsModule {}
