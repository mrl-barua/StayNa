import { ApiProperty, ApiPropertyOptional } from '@nestjs/swagger';
import {
  IsBoolean,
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

export class CreateBillTemplateDto {
  @ApiProperty({
    example: 'Electricity',
    description:
      'Charge label — the generated bill reads "<description> for <Month Year>".',
  })
  @IsString()
  @IsNotEmpty()
  @MaxLength(200)
  description!: string;

  @ApiProperty({ example: 450 })
  @IsNumber({ maxDecimalPlaces: 2 })
  @IsPositive()
  amount!: number;

  // Capped at 28 like Tenancy.dueDay, so every month has the due date.
  @ApiProperty({
    example: 5,
    description: 'Day of month the generated bill falls due (1-28).',
  })
  @IsInt()
  @Min(1)
  @Max(28)
  dueDay!: number;

  @ApiPropertyOptional({
    description:
      'Scope to one tenancy in the house. Omit for house-wide: the template ' +
      'then bills every ACTIVE tenancy in the house each period.',
  })
  @IsOptional()
  @IsUUID()
  tenancyId?: string;
}

export class UpdateBillTemplateDto {
  @ApiPropertyOptional({ example: 'Electricity' })
  @IsOptional()
  @IsString()
  @IsNotEmpty()
  @MaxLength(200)
  description?: string;

  @ApiPropertyOptional({ example: 500 })
  @IsOptional()
  @IsNumber({ maxDecimalPlaces: 2 })
  @IsPositive()
  amount?: number;

  @ApiPropertyOptional({ example: 5, description: 'Due day of month (1-28).' })
  @IsOptional()
  @IsInt()
  @Min(1)
  @Max(28)
  dueDay?: number;

  @ApiPropertyOptional({
    description: 'Pause/resume monthly generation (false stops the cron).',
  })
  @IsOptional()
  @IsBoolean()
  active?: boolean;
}
