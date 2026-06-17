import { Module } from '@nestjs/common';
import { BrandingModule } from '../branding/branding.module';
import { RoomsModule } from '../rooms/rooms.module';
import { SubscriptionModule } from '../subscription/subscription.module';
import { TenanciesController } from './tenancies.controller';
import { TenanciesService } from './tenancies.service';

@Module({
  imports: [BrandingModule, RoomsModule, SubscriptionModule],
  controllers: [TenanciesController],
  providers: [TenanciesService],
})
export class TenanciesModule {}
