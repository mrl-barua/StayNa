import { ApiProperty, ApiPropertyOptional } from '@nestjs/swagger';
import { ExpenseCategory } from '@prisma/client';
import {
  IsDateString,
  IsEnum,
  IsNumber,
  IsOptional,
  IsPositive,
  IsString,
  Matches,
  MaxLength,
} from 'class-validator';
import { CursorPageQueryDto } from '../../common/pagination';

export class CreateExpenseDto {
  @ApiProperty({ enum: ExpenseCategory, example: ExpenseCategory.REPAIRS })
  @IsEnum(ExpenseCategory)
  category!: ExpenseCategory;

  @ApiProperty({ example: 1200 })
  @IsNumber({ maxDecimalPlaces: 2 })
  @IsPositive()
  amount!: number;

  // Plain calendar date only (the CreateExtraBillDto.dueDate treatment): an
  // offset datetime would silently shift the Manila date when stored into
  // the @db.Date column.
  @ApiProperty({
    example: '2026-07-05',
    description:
      'Day the expense was incurred — plain YYYY-MM-DD (Manila calendar date)',
  })
  @Matches(/^\d{4}-\d{2}-\d{2}$/, {
    message: 'incurredOn must be a plain YYYY-MM-DD date (no time or timezone)',
  })
  @IsDateString(
    { strict: true },
    { message: 'incurredOn must be a valid calendar date' },
  )
  incurredOn!: string;

  @ApiPropertyOptional({ example: 'Plumber — bathroom leak' })
  @IsOptional()
  @IsString()
  @MaxLength(500)
  note?: string;
}

export class UpdateExpenseDto {
  @ApiPropertyOptional({ enum: ExpenseCategory })
  @IsOptional()
  @IsEnum(ExpenseCategory)
  category?: ExpenseCategory;

  @ApiPropertyOptional({ example: 1200 })
  @IsOptional()
  @IsNumber({ maxDecimalPlaces: 2 })
  @IsPositive()
  amount?: number;

  @ApiPropertyOptional({ example: '2026-07-05' })
  @IsOptional()
  @Matches(/^\d{4}-\d{2}-\d{2}$/, {
    message: 'incurredOn must be a plain YYYY-MM-DD date (no time or timezone)',
  })
  @IsDateString(
    { strict: true },
    { message: 'incurredOn must be a valid calendar date' },
  )
  incurredOn?: string;

  @ApiPropertyOptional({ example: 'Plumber — bathroom leak' })
  @IsOptional()
  @IsString()
  @MaxLength(500)
  note?: string;
}

export class ListExpensesQueryDto extends CursorPageQueryDto {
  @ApiPropertyOptional({ enum: ExpenseCategory })
  @IsOptional()
  @IsEnum(ExpenseCategory)
  category?: ExpenseCategory;

  @ApiPropertyOptional({
    example: '2026-07-01',
    description: 'Only expenses incurred on/after — plain YYYY-MM-DD',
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
    description: 'Only expenses incurred on/before — plain YYYY-MM-DD',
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
}
