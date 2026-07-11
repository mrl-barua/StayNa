import { Module } from '@nestjs/common';
import { SubscriptionModule } from '../subscription/subscription.module';
import { MaintenanceCron } from './maintenance.cron';
import { UploadGcCron } from './upload-gc.cron';

/** Housekeeping only — no controllers; the daily retention + upload-GC crons. */
@Module({
  imports: [SubscriptionModule],
  providers: [MaintenanceCron, UploadGcCron],
})
export class MaintenanceModule {}
