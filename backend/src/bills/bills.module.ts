import { Module } from '@nestjs/common';
import { BillsController } from './bills.controller';
import { BillsService } from './bills.service';
import { RentBillsCron } from './rent-bills.cron';

@Module({
  controllers: [BillsController],
  providers: [BillsService, RentBillsCron],
})
export class BillsModule {}
