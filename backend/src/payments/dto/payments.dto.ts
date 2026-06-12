import { ApiProperty } from '@nestjs/swagger';
import { Type } from 'class-transformer';
import {
  IsEnum,
  IsNotEmpty,
  IsNumber,
  IsOptional,
  IsPositive,
  IsString,
} from 'class-validator';
import { PaymentStatus } from '@prisma/client';

export class SubmitPaymentDto {
  // Multipart fields arrive as strings; @Type coerces before validation.
  @ApiProperty({ example: 1500 })
  @Type(() => Number)
  @IsNumber({ maxDecimalPlaces: 2 })
  @IsPositive()
  amount: number;
}

export class RejectPaymentDto {
  @ApiProperty({
    example: 'Reference number on the receipt does not match any deposit',
    description: 'Shown to the tenant (DESIGN.md: rejection requires a reason)',
  })
  @IsString()
  @IsNotEmpty()
  reason: string;
}

export class ListPaymentsQueryDto {
  @ApiProperty({ required: false, enum: PaymentStatus })
  @IsOptional()
  @IsEnum(PaymentStatus)
  status?: PaymentStatus;
}
