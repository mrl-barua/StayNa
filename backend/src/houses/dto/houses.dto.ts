import { ApiProperty } from '@nestjs/swagger';
import { IsNotEmpty, IsOptional, IsString } from 'class-validator';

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
}
