import { Module } from '@nestjs/common';
import { SubscriptionModule } from '../subscription/subscription.module';
import { BillsController } from './bills.controller';
import { BillsService } from './bills.service';
import { DueDateRemindersCron } from './due-date-reminders.cron';
import { RentBillsCron } from './rent-bills.cron';

@Module({
  imports: [SubscriptionModule],
  controllers: [BillsController],
  providers: [BillsService, RentBillsCron, DueDateRemindersCron],
  exports: [BillsService],
})
export class BillsModule {}
