import { Module } from '@nestjs/common';
import { BillsModule } from '../bills/bills.module';
import { SubscriptionModule } from '../subscription/subscription.module';
import { CatalogService } from './catalog.service';
import { OrderingController } from './ordering.controller';
import { OrdersService } from './orders.service';

@Module({
  imports: [BillsModule, SubscriptionModule],
  controllers: [OrderingController],
  providers: [CatalogService, OrdersService],
})
export class OrderingModule {}
