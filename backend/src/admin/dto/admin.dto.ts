import { ApiProperty } from '@nestjs/swagger';
import { Tier } from '@prisma/client';
import {
  IsDateString,
  IsEmail,
  IsEnum,
  IsNotEmpty,
  IsOptional,
  IsString,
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
