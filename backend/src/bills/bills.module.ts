import { Module } from '@nestjs/common';
import { SubscriptionModule } from '../subscription/subscription.module';
import { BillTemplatesController } from './bill-templates.controller';
import { BillTemplatesService } from './bill-templates.service';
import { BillsController } from './bills.controller';
import { BillsService } from './bills.service';
import { DueDateRemindersCron } from './due-date-reminders.cron';
import { RentBillsCron } from './rent-bills.cron';
import { TemplateBillsCron } from './template-bills.cron';

@Module({
  imports: [SubscriptionModule],
  controllers: [BillsController, BillTemplatesController],
  providers: [
    BillsService,
    BillTemplatesService,
    RentBillsCron,
    DueDateRemindersCron,
    TemplateBillsCron,
  ],
  exports: [BillsService],
})
export class BillsModule {}
