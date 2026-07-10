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
