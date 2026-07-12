import { ApiProperty } from '@nestjs/swagger';
import { IsBoolean } from 'class-validator';

/**
 * `PATCH /reports/email-subscription` body — owner opt-in/out of the
 * monthly emailed report exports (MonthlyReportEmailCron). Available to any
 * owner regardless of tier; see ReportsService.setEmailSubscription for why.
 */
export class PatchEmailSubscriptionDto {
  @ApiProperty({
    description: 'Whether to email this owner the monthly report exports.',
  })
  @IsBoolean()
  enabled!: boolean;
}

/** Shared response shape for both GET and PATCH `/reports/email-subscription`. */
export interface EmailSubscriptionState {
  enabled: boolean;
}
