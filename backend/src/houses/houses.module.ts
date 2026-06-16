import { Module } from '@nestjs/common';
import { SubscriptionModule } from '../subscription/subscription.module';
import { HousesController } from './houses.controller';
import { HousesService } from './houses.service';

@Module({
  imports: [SubscriptionModule],
  controllers: [HousesController],
  providers: [HousesService],
  exports: [HousesService],
})
export class HousesModule {}
