import { ApiProperty } from '@nestjs/swagger';
import {
  IsNotEmpty,
  IsNumber,
  IsOptional,
  IsString,
  Min,
} from 'class-validator';

export class CreateHouseDto {
  @ApiProperty({ example: 'Mabini Street House' })
  @IsString()
  @IsNotEmpty()
  name: string;

  @ApiProperty({ example: '123 Mabini St, Quezon City' })
  @IsString()
  @IsNotEmpty()
  address: string;
}

export class UpdateHouseDto {
  @ApiProperty({ required: false })
  @IsOptional()
  @IsString()
  @IsNotEmpty()
  name?: string;

  @ApiProperty({ required: false })
  @IsOptional()
  @IsString()
  @IsNotEmpty()
  address?: string;

  @ApiProperty({
    required: false,
    example: 500,
    description: 'Default per-guest fee (₱) for rooms without their own rate',
  })
  @IsOptional()
  @IsNumber({ maxDecimalPlaces: 2 })
  @Min(0)
  defaultGuestFee?: number;
}
