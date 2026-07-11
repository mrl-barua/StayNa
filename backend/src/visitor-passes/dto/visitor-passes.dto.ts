import { ApiProperty, ApiPropertyOptional } from '@nestjs/swagger';
import { VisitorPassStatus } from '@prisma/client';
import { Type } from 'class-transformer';
import {
  IsDateString,
  IsEnum,
  IsInt,
  IsNotEmpty,
  IsOptional,
  IsString,
  IsUUID,
  Matches,
  Max,
  MaxLength,
  Min,
} from 'class-validator';
import { CursorPageQueryDto } from '../../common/pagination';

/** Longest visit a single pass may cover (DTO-level cap). */
export const MAX_VISIT_DURATION_DAYS = 30;

export class CreateVisitorPassDto {
  @ApiProperty({ example: 'Maria Santos' })
  @IsString()
  @IsNotEmpty()
  @MaxLength(120)
  visitorName!: string;

  // Plain calendar date only (the CreateExtraBillDto.dueDate treatment): an
  // offset datetime like "2026-07-15T22:00:00+02:00" would silently shift the
  // Manila visit date when stored into the @db.Date column. Past dates are
  // rejected at the service layer against the Manila calendar.
  @ApiProperty({
    example: '2026-07-15',
    description: 'Visit date — plain YYYY-MM-DD (Manila calendar date)',
  })
  @Matches(/^\d{4}-\d{2}-\d{2}$/, {
    message: 'visitDate must be a plain YYYY-MM-DD date (no time or timezone)',
  })
  @IsDateString(
    { strict: true },
    { message: 'visitDate must be a valid calendar date' },
  )
  visitDate!: string;

  @ApiProperty({ example: 2, minimum: 1, maximum: MAX_VISIT_DURATION_DAYS })
  @Type(() => Number)
  @IsInt()
  @Min(1)
  @Max(MAX_VISIT_DURATION_DAYS)
  durationDays!: number;

  @ApiPropertyOptional({ example: 'My cousin visiting for the fiesta.' })
  @IsOptional()
  @IsString()
  @MaxLength(500)
  note?: string;
}

export class DenyVisitorPassDto {
  @ApiPropertyOptional({
    example: 'House is full that weekend.',
    description: 'Optional reason shown to the tenant.',
  })
  @IsOptional()
  @IsString()
  @MaxLength(500)
  decisionNote?: string;
}

export class ListVisitorPassesQueryDto extends CursorPageQueryDto {
  @ApiPropertyOptional({ enum: VisitorPassStatus })
  @IsOptional()
  @IsEnum(VisitorPassStatus)
  status?: VisitorPassStatus;
}

export class ListOwnerVisitorPassesQueryDto extends ListVisitorPassesQueryDto {
  @ApiPropertyOptional({
    description: "Only passes in this house (scoped to the caller's houses).",
  })
  @IsOptional()
  @IsUUID()
  houseId?: string;
}
