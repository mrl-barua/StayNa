import { ApiProperty, ApiPropertyOptional } from '@nestjs/swagger';
import {
  IsDateString,
  IsIn,
  IsNotEmpty,
  IsNumber,
  IsOptional,
  IsPositive,
  IsString,
  IsUUID,
  Matches,
  MaxLength,
} from 'class-validator';
import { CursorPageQueryDto } from '../../common/pagination';
import type { BillStatus } from '../bill-status';

export class CreateExtraBillDto {
  @ApiProperty({ example: 'Electricity — May 2026' })
  @IsString()
  @IsNotEmpty()
  @MaxLength(200)
  description!: string;

  @ApiProperty({ example: 450 })
  @IsNumber({ maxDecimalPlaces: 2 })
  @IsPositive()
  amount!: number;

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
  dueDate!: string;
}

export class VoidBillDto {
  @ApiProperty({
    example: 'Wrong amount — re-issued as a corrected bill.',
    description: 'Why the bill is being voided (shown to the tenant).',
  })
  @IsString()
  @IsNotEmpty()
  @MaxLength(500)
  reason!: string;
}

export class OwnerBillsQueryDto extends CursorPageQueryDto {
  @ApiPropertyOptional({
    enum: ['UNPAID', 'PARTIAL', 'PAID', 'OVERDUE'],
    description: 'Filter by derived status (computed, not stored).',
  })
  @IsOptional()
  @IsIn(['UNPAID', 'PARTIAL', 'PAID', 'OVERDUE'])
  status?: BillStatus;

  // Plain calendar dates only, like CreateExtraBillDto.dueDate: an offset
  // datetime would silently shift the Manila boundary being compared against
  // the @db.Date column.
  @ApiPropertyOptional({
    example: '2026-07-01',
    description: 'Only bills due on/after — plain YYYY-MM-DD (Manila calendar date)',
  })
  @IsOptional()
  @Matches(/^\d{4}-\d{2}-\d{2}$/, {
    message: 'from must be a plain YYYY-MM-DD date (no time or timezone)',
  })
  @IsDateString(
    { strict: true },
    { message: 'from must be a valid calendar date' },
  )
  from?: string;

  @ApiPropertyOptional({
    example: '2026-07-31',
    description: 'Only bills due on/before — plain YYYY-MM-DD (Manila calendar date)',
  })
  @IsOptional()
  @Matches(/^\d{4}-\d{2}-\d{2}$/, {
    message: 'to must be a plain YYYY-MM-DD date (no time or timezone)',
  })
  @IsDateString(
    { strict: true },
    { message: 'to must be a valid calendar date' },
  )
  to?: string;

  @ApiPropertyOptional({
    description: "Only bills in this house (scoped to the caller's houses).",
  })
  @IsOptional()
  @IsUUID()
  houseId?: string;
}
