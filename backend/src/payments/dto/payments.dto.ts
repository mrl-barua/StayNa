import { ApiProperty, ApiPropertyOptional } from '@nestjs/swagger';
import { Type } from 'class-transformer';
import {
  IsEnum,
  IsInt,
  IsNotEmpty,
  IsNumber,
  IsOptional,
  IsPositive,
  IsString,
  Max,
  MaxLength,
  Min,
} from 'class-validator';
import { PaymentStatus } from '@prisma/client';

export class SubmitPaymentDto {
  // Multipart fields arrive as strings; @Type coerces before validation.
  @ApiProperty({ example: 1500 })
  @Type(() => Number)
  @IsNumber({ maxDecimalPlaces: 2 })
  @IsPositive()
  amount!: number;
}

export class RejectPaymentDto {
  @ApiProperty({
    example: 'Reference number on the receipt does not match any deposit',
    description: 'Shown to the tenant (DESIGN.md: rejection requires a reason)',
  })
  @IsString()
  @IsNotEmpty()
  @MaxLength(500)
  reason!: string;
}

export class ListPaymentsQueryDto {
  @ApiProperty({ required: false, enum: PaymentStatus })
  @IsOptional()
  @IsEnum(PaymentStatus)
  status?: PaymentStatus;

  @ApiPropertyOptional({
    example: 20,
    minimum: 1,
    maximum: 100,
    default: 20,
    description:
      'Page size (newest first). Capped so a stray value can’t pull the whole table.',
  })
  @IsOptional()
  @Type(() => Number)
  @IsInt()
  @Min(1)
  @Max(100)
  limit?: number;

  @ApiPropertyOptional({
    description:
      'Opaque cursor (a submission id) from the previous page’s nextCursor. Omit for the first page.',
  })
  @IsOptional()
  @IsString()
  cursor?: string;
}
