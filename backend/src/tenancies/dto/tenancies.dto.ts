import { ApiProperty } from '@nestjs/swagger';
import {
  IsBoolean,
  IsDateString,
  IsEnum,
  IsIn,
  IsInt,
  IsNotEmpty,
  IsNumber,
  IsOptional,
  IsPositive,
  IsString,
  IsUUID,
  Matches,
  Max,
  MaxLength,
  Min,
} from 'class-validator';
import { TenancyStatus } from '@prisma/client';
import { CursorPageQueryDto } from '../../common/pagination';

export class CreateTenancyDto {
  @ApiProperty({ example: 'Juan Dela Cruz' })
  @IsString()
  @IsNotEmpty()
  @MaxLength(120)
  tenantName!: string;

  @ApiProperty({ example: 4500 })
  @IsNumber({ maxDecimalPlaces: 2 })
  @IsPositive()
  monthlyRent!: number;

  @ApiProperty({ minimum: 1, maximum: 28, example: 5 })
  @IsInt()
  @Min(1)
  @Max(28)
  dueDay!: number;

  @ApiProperty({
    example: '2026-07-01',
    description: 'Move-in date (ISO date)',
  })
  @IsDateString()
  moveIn!: string;

  @ApiProperty({ required: false, example: 4500 })
  @IsOptional()
  @IsNumber({ maxDecimalPlaces: 2 })
  @Min(0)
  depositHeld?: number;

  @ApiProperty({ required: false, example: 4500 })
  @IsOptional()
  @IsNumber({ maxDecimalPlaces: 2 })
  @Min(0)
  advanceHeld?: number;

  @ApiProperty({
    required: false,
    minimum: 0,
    maximum: 30,
    example: 3,
    description:
      'Days after the due date before an unpaid bill counts as overdue.',
  })
  @IsOptional()
  @IsInt()
  @Min(0)
  @Max(30)
  graceDays?: number;

  @ApiProperty({
    required: false,
    example: 'GCash, cash',
    description: 'Free-text accepted payment methods, agreed with the tenant.',
  })
  @IsOptional()
  @IsString()
  @MaxLength(300)
  acceptedMethods?: string;

  @ApiProperty({
    required: false,
    example: '5% penalty after 7 days overdue',
    description: 'Free-text late-payment rules, agreed with the tenant.',
  })
  @IsOptional()
  @IsString()
  @MaxLength(500)
  lateRules?: string;
}

export class UpdateTenancyDto {
  @ApiProperty({ required: false })
  @IsOptional()
  @IsString()
  @IsNotEmpty()
  @MaxLength(120)
  tenantName?: string;

  @ApiProperty({ required: false })
  @IsOptional()
  @IsNumber({ maxDecimalPlaces: 2 })
  @IsPositive()
  monthlyRent?: number;

  @ApiProperty({ required: false, minimum: 1, maximum: 28 })
  @IsOptional()
  @IsInt()
  @Min(1)
  @Max(28)
  dueDay?: number;

  @ApiProperty({ required: false })
  @IsOptional()
  @IsNumber({ maxDecimalPlaces: 2 })
  @Min(0)
  depositHeld?: number;

  @ApiProperty({ required: false })
  @IsOptional()
  @IsNumber({ maxDecimalPlaces: 2 })
  @Min(0)
  advanceHeld?: number;

  @ApiProperty({
    required: false,
    minimum: 0,
    maximum: 30,
    description:
      'Days after the due date before an unpaid bill counts as overdue.',
  })
  @IsOptional()
  @IsInt()
  @Min(0)
  @Max(30)
  graceDays?: number;

  @ApiProperty({
    required: false,
    description: 'Free-text accepted payment methods, agreed with the tenant.',
  })
  @IsOptional()
  @IsString()
  @MaxLength(300)
  acceptedMethods?: string;

  @ApiProperty({
    required: false,
    description: 'Free-text late-payment rules, agreed with the tenant.',
  })
  @IsOptional()
  @IsString()
  @MaxLength(500)
  lateRules?: string;
}

export class ArchiveTenancyDto {
  @ApiProperty({ required: false, example: '2026-08-31' })
  @IsOptional()
  @IsDateString()
  moveOut?: string;

  @ApiProperty({
    required: false,
    example: 'Deposit returned in cash, minus ₱500 for broken chair',
  })
  @IsOptional()
  @IsString()
  @MaxLength(500)
  moveOutNote?: string;

  @ApiProperty({
    required: false,
    description:
      'Settlement: consume the held deposit against the tenancy\'s ' +
      'outstanding bills (oldest first). Any unapplied remainder is recorded ' +
      'as refund-due in the audit trail. 409s when nothing is held.',
  })
  @IsOptional()
  @IsBoolean()
  applyDeposit?: boolean;

  @ApiProperty({
    required: false,
    description:
      'Settlement: consume the held advance against outstanding bills, ' +
      'same semantics as applyDeposit (deposit is consumed first when both).',
  })
  @IsOptional()
  @IsBoolean()
  applyAdvance?: boolean;
}

export class TransferTenancyDto {
  @ApiProperty({
    description: "Target room id (must belong to the caller's houses).",
  })
  @IsUUID()
  roomId!: string;

  // Plain calendar date only, like CreateExtraBillDto.dueDate: an offset
  // datetime would silently shift the Manila day the proration splits on.
  @ApiProperty({
    example: '2026-07-15',
    description:
      'Transfer date — plain YYYY-MM-DD (Manila calendar date). Must fall ' +
      'inside the current billing period or the next one; earlier dates ' +
      'would rewrite settled history and are rejected.',
  })
  @Matches(/^\d{4}-\d{2}-\d{2}$/, {
    message:
      'effectiveDate must be a plain YYYY-MM-DD date (no time or timezone)',
  })
  @IsDateString(
    { strict: true },
    { message: 'effectiveDate must be a valid calendar date' },
  )
  effectiveDate!: string;

  @ApiProperty({
    required: false,
    example: 5000,
    description:
      'Monthly rent in the target room; defaults to the current rent.',
  })
  @IsOptional()
  @IsNumber({ maxDecimalPlaces: 2 })
  @IsPositive()
  newRent?: number;
}

export class ListTenanciesQueryDto extends CursorPageQueryDto {
  @ApiProperty({ required: false, enum: TenancyStatus })
  @IsOptional()
  @IsEnum(TenancyStatus)
  status?: TenancyStatus;

  @ApiProperty({
    required: false,
    example: 'Juan',
    description: 'Case-insensitive tenant-name search (substring match).',
  })
  @IsOptional()
  @IsString()
  @IsNotEmpty()
  @MaxLength(120)
  q?: string;
}

/** Invite lifecycle buckets — derived, never stored (mirrors bill status). */
export const INVITE_STATUSES = ['active', 'used', 'expired'] as const;
export type InviteStatus = (typeof INVITE_STATUSES)[number];

export class ListInvitesQueryDto {
  @ApiProperty({ required: false, enum: INVITE_STATUSES })
  @IsOptional()
  @IsIn(INVITE_STATUSES)
  status?: InviteStatus;

  @ApiProperty({
    required: false,
    description: "Only invites in this house (scoped to the caller's houses).",
  })
  @IsOptional()
  @IsUUID()
  houseId?: string;
}
