import { Module } from '@nestjs/common';
import { BillsModule } from '../bills/bills.module';
import { BrandingModule } from '../branding/branding.module';
import { RoomsModule } from '../rooms/rooms.module';
import { SubscriptionModule } from '../subscription/subscription.module';
import { TenanciesController } from './tenancies.controller';
import { TenanciesService } from './tenancies.service';

@Module({
  imports: [BillsModule, BrandingModule, RoomsModule, SubscriptionModule],
  controllers: [TenanciesController],
  providers: [TenanciesService],
})
export class TenanciesModule {}
