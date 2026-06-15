import { Module } from '@nestjs/common';
import { HousesModule } from '../houses/houses.module';
import { SubscriptionModule } from '../subscription/subscription.module';
import { RoomsController } from './rooms.controller';
import { RoomsService } from './rooms.service';

@Module({
  imports: [HousesModule, SubscriptionModule],
  controllers: [RoomsController],
  providers: [RoomsService],
  exports: [RoomsService],
})
export class RoomsModule {}
