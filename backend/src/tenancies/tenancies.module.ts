import { Module } from '@nestjs/common';
import { RoomsModule } from '../rooms/rooms.module';
import { SubscriptionModule } from '../subscription/subscription.module';
import { TenanciesController } from './tenancies.controller';
import { TenanciesService } from './tenancies.service';

@Module({
  imports: [RoomsModule, SubscriptionModule],
  controllers: [TenanciesController],
  providers: [TenanciesService],
})
export class TenanciesModule {}
