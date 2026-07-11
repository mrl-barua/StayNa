import { ApiProperty } from '@nestjs/swagger';
import { Tier } from '@prisma/client';
import { IsEnum, IsOptional, IsString, MaxLength } from 'class-validator';

/** Owner asks the admin to move them to a higher tier (offline payment). */
export class RequestUpgradeDto {
  @ApiProperty({ enum: Tier, example: Tier.STANDARD })
  @IsEnum(Tier)
  requestedTier!: Tier;

  @ApiProperty({
    required: false,
    example: 'Expanding to a second house next month.',
  })
  @IsOptional()
  @IsString()
  @MaxLength(500)
  note?: string;
}

/** Owner asks the admin to move them to a lower tier (offline handling). */
export class RequestDowngradeDto {
  @ApiProperty({ enum: Tier, example: Tier.FREE })
  @IsEnum(Tier)
  requestedTier!: Tier;

  @ApiProperty({
    required: false,
    example: 'Scaling back to one house.',
  })
  @IsOptional()
  @IsString()
  @MaxLength(500)
  note?: string;
}
