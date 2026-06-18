import { ApiProperty, ApiPropertyOptional } from '@nestjs/swagger';
import { Tier } from '@prisma/client';
import { Type } from 'class-transformer';
import {
  IsDateString,
  IsEmail,
  IsEnum,
  IsInt,
  IsNotEmpty,
  IsOptional,
  IsString,
  Max,
  Min,
  ValidateIf,
} from 'class-validator';

export class CreateOwnerDto {
  @ApiProperty({ example: 'Juan Dela Cruz' })
  @IsString()
  @IsNotEmpty()
  name: string;

  @ApiProperty({ example: 'owner@example.com' })
  @IsEmail()
  email: string;

  @ApiProperty({ required: false, example: '+639171234567' })
  @IsOptional()
  @IsString()
  phone?: string;
}

/**
 * Admin sets an owner's paid tier and/or records the offline payment's
 * paid-through date. Both fields optional so the admin can bump the tier and
 * record payment independently. `tierPaidThru: null` clears the date (e.g. on
 * downgrade to FREE). At least one field must be present.
 */
export class SetSubscriptionDto {
  @ApiProperty({ required: false, enum: Tier, example: Tier.STANDARD })
  @IsOptional()
  @IsEnum(Tier)
  tier?: Tier;

  @ApiProperty({
    required: false,
    nullable: true,
    example: '2026-12-31',
    description: 'Date the offline payment covers through; null to clear.',
  })
  @IsOptional()
  @ValidateIf((o: SetSubscriptionDto) => o.tierPaidThru !== null)
  @IsDateString()
  tierPaidThru?: string | null;
}

/**
 * Search + pagination for the owners list. `search` matches name/email
 * (case-insensitive `contains`). Page is 1-based; limit is capped so a stray
 * value can't pull the whole table.
 */
export class ListOwnersQueryDto {
  @ApiPropertyOptional({ example: 'juan', description: 'Match name or email.' })
  @IsOptional()
  @IsString()
  search?: string;

  @ApiPropertyOptional({ example: 1, minimum: 1, default: 1 })
  @IsOptional()
  @Type(() => Number)
  @IsInt()
  @Min(1)
  page?: number;

  @ApiPropertyOptional({ example: 20, minimum: 1, maximum: 100, default: 20 })
  @IsOptional()
  @Type(() => Number)
  @IsInt()
  @Min(1)
  @Max(100)
  limit?: number;
}

/** Pagination + optional target filter for the audit log (newest first). */
export class ListAuditLogsQueryDto {
  @ApiPropertyOptional({
    description: 'Only entries whose targetId equals this value.',
  })
  @IsOptional()
  @IsString()
  targetId?: string;

  @ApiPropertyOptional({ example: 1, minimum: 1, default: 1 })
  @IsOptional()
  @Type(() => Number)
  @IsInt()
  @Min(1)
  page?: number;

  @ApiPropertyOptional({ example: 50, minimum: 1, maximum: 100, default: 50 })
  @IsOptional()
  @Type(() => Number)
  @IsInt()
  @Min(1)
  @Max(100)
  limit?: number;
}
