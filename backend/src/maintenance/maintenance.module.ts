import { Module } from '@nestjs/common';
import { MaintenanceCron } from './maintenance.cron';

/** Housekeeping only — no controllers; just the daily retention cron. */
@Module({
  providers: [MaintenanceCron],
})
export class MaintenanceModule {}
