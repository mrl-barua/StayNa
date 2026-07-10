import { Module } from '@nestjs/common';
import { MaintenanceCron } from './maintenance.cron';
import { UploadGcCron } from './upload-gc.cron';

/** Housekeeping only — no controllers; the daily retention + upload-GC crons. */
@Module({
  providers: [MaintenanceCron, UploadGcCron],
})
export class MaintenanceModule {}
