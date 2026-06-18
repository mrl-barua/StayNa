import { ApiProperty, ApiPropertyOptional } from '@nestjs/swagger';
import {
  IsDateString,
  IsIn,
  IsNotEmpty,
  IsNumber,
  IsOptional,
  IsPositive,
  IsString,
} from 'class-validator';
import type { BillStatus } from '../bill-status';

export class CreateExtraBillDto {
  @ApiProperty({ example: 'Electricity — May 2026' })
  @IsString()
  @IsNotEmpty()
  description: string;

  @ApiProperty({ example: 450 })
  @IsNumber({ maxDecimalPlaces: 2 })
  @IsPositive()
  amount: number;

  @ApiProperty({ example: '2026-07-05', description: 'Due date (ISO date)' })
  @IsDateString()
  dueDate: string;
}

export class VoidBillDto {
  @ApiProperty({
    example: 'Wrong amount — re-issued as a corrected bill.',
    description: 'Why the bill is being voided (shown to the tenant).',
  })
  @IsString()
  @IsNotEmpty()
  reason: string;
}

export class OwnerBillsQueryDto {
  @ApiPropertyOptional({
    enum: ['UNPAID', 'PARTIAL', 'PAID', 'OVERDUE'],
    description: 'Filter by derived status (computed, not stored).',
  })
  @IsOptional()
  @IsIn(['UNPAID', 'PARTIAL', 'PAID', 'OVERDUE'])
  status?: BillStatus;
}
