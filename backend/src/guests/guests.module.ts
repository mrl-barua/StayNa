import { Module } from '@nestjs/common';
import { SubscriptionModule } from '../subscription/subscription.module';
import { UploadsModule } from '../uploads/uploads.module';
import { GuestsController } from './guests.controller';
import { GuestsService } from './guests.service';

@Module({
  imports: [SubscriptionModule, UploadsModule],
  controllers: [GuestsController],
  providers: [GuestsService],
})
export class GuestsModule {}
