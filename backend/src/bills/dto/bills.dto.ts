import { ApiProperty, ApiPropertyOptional } from '@nestjs/swagger';
import {
  IsDateString,
  IsIn,
  IsNotEmpty,
  IsNumber,
  IsOptional,
  IsPositive,
  IsString,
  Matches,
  MaxLength,
} from 'class-validator';
import type { BillStatus } from '../bill-status';

export class CreateExtraBillDto {
  @ApiProperty({ example: 'Electricity — May 2026' })
  @IsString()
  @IsNotEmpty()
  @MaxLength(200)
  description: string;

  @ApiProperty({ example: 450 })
  @IsNumber({ maxDecimalPlaces: 2 })
  @IsPositive()
  amount: number;

  // Plain calendar date only (matches statements' parseDate): an offset
  // datetime like "2026-07-05T22:00:00+02:00" would silently shift the Manila
  // due date when stored into the @db.Date column.
  @ApiProperty({
    example: '2026-07-05',
    description: 'Due date — plain YYYY-MM-DD (Manila calendar date)',
  })
  @Matches(/^\d{4}-\d{2}-\d{2}$/, {
    message: 'dueDate must be a plain YYYY-MM-DD date (no time or timezone)',
  })
  @IsDateString(
    { strict: true },
    { message: 'dueDate must be a valid calendar date' },
  )
  dueDate: string;
}

export class VoidBillDto {
  @ApiProperty({
    example: 'Wrong amount — re-issued as a corrected bill.',
    description: 'Why the bill is being voided (shown to the tenant).',
  })
  @IsString()
  @IsNotEmpty()
  @MaxLength(500)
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
