import { ApiProperty } from '@nestjs/swagger';
import {
  IsDateString,
  IsNotEmpty,
  IsNumber,
  IsPositive,
  IsString,
} from 'class-validator';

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
