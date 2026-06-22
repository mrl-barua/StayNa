import { ApiProperty } from '@nestjs/swagger';
import { Type } from 'class-transformer';
import {
  ArrayMinSize,
  IsArray,
  IsBoolean,
  IsInt,
  IsNotEmpty,
  IsNumberString,
  IsOptional,
  IsString,
  Max,
  MaxLength,
  Min,
  ValidateNested,
} from 'class-validator';

export class SetOrderingDto {
  @ApiProperty() @IsBoolean() enabled: boolean;
}

export class CreateCatalogItemDto {
  @ApiProperty() @IsString() @IsNotEmpty() @MaxLength(120) name: string;
  @ApiProperty({ description: '₱, up to 2dp, as a string' })
  @IsNumberString()
  price: string;
  @ApiProperty({ required: false })
  @IsOptional()
  @IsString()
  @MaxLength(60)
  category?: string;
}

export class UpdateCatalogItemDto {
  @ApiProperty({ required: false })
  @IsOptional()
  @IsString()
  @MaxLength(120)
  name?: string;
  @ApiProperty({ required: false })
  @IsOptional()
  @IsNumberString()
  price?: string;
  @ApiProperty({ required: false })
  @IsOptional()
  @IsString()
  @MaxLength(60)
  category?: string;
  @ApiProperty({ required: false })
  @IsOptional()
  @IsBoolean()
  available?: boolean;
}

export class OrderLineDto {
  @ApiProperty() @IsString() @IsNotEmpty() catalogItemId: string;
  @ApiProperty() @IsInt() @Min(1) @Max(99) quantity: number;
}

export class PlaceOrderDto {
  @ApiProperty({ type: [OrderLineDto] })
  @IsArray()
  @ArrayMinSize(1)
  @ValidateNested({ each: true })
  @Type(() => OrderLineDto)
  lines: OrderLineDto[];

  @ApiProperty({ required: false })
  @IsOptional()
  @IsString()
  @MaxLength(280)
  note?: string;
}

export class DeclineOrderDto {
  @ApiProperty({ required: false })
  @IsOptional()
  @IsString()
  @MaxLength(280)
  reason?: string;
}
