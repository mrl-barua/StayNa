import { ApiProperty } from '@nestjs/swagger';
import { OrderSlot } from '@prisma/client';
import { Type } from 'class-transformer';
import {
  ArrayMinSize,
  IsArray,
  IsBoolean,
  IsEnum,
  IsInt,
  IsISO8601,
  IsNotEmpty,
  IsOptional,
  IsString,
  Matches,
  Max,
  MaxLength,
  Min,
  ValidateNested,
} from 'class-validator';

/** Regex: positive amount, 1–8 integer digits, optional up-to-2 decimal places.
 *  Rejects negatives, zero-leading nonsense like "00.5", over-precision, and
 *  astronomically large amounts (> 99,999,999.99). */
const PRICE_REGEX = /^\d{1,8}(\.\d{1,2})?$/;
const PRICE_MESSAGE =
  'price must be a positive amount with up to 8 digits and 2 decimals';

export class SetOrderingDto {
  @ApiProperty() @IsBoolean() enabled!: boolean;
}

export class CreateCatalogItemDto {
  @ApiProperty() @IsString() @IsNotEmpty() @MaxLength(120) name!: string;
  @ApiProperty({ description: '₱, up to 2dp, as a string e.g. "50.00"' })
  @Matches(PRICE_REGEX, { message: PRICE_MESSAGE })
  price!: string;
  @ApiProperty({ required: false })
  @IsOptional()
  @IsString()
  @MaxLength(60)
  category?: string;
  @ApiProperty({
    required: false,
    description: 'Remaining units. Omit for untracked/unlimited stock.',
  })
  @IsOptional()
  @IsInt()
  @Min(0)
  stockCount?: number;
  @ApiProperty({
    required: false,
    description:
      '₱ promo price, up to 2dp, as a string. Must be less than `price`.',
  })
  @IsOptional()
  @Matches(PRICE_REGEX, { message: PRICE_MESSAGE })
  promoPrice?: string;
  @ApiProperty({
    required: false,
    description: 'Promo window start (ISO datetime). Omit for immediately active.',
  })
  @IsOptional()
  @IsISO8601()
  promoStartsAt?: string;
  @ApiProperty({
    required: false,
    description: 'Promo window end (ISO datetime). Omit for open-ended.',
  })
  @IsOptional()
  @IsISO8601()
  promoEndsAt?: string;
}

export class UpdateCatalogItemDto {
  @ApiProperty({ required: false })
  @IsOptional()
  @IsString()
  @MaxLength(120)
  name?: string;
  @ApiProperty({ required: false })
  @IsOptional()
  @Matches(PRICE_REGEX, { message: PRICE_MESSAGE })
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
  @ApiProperty({
    required: false,
    nullable: true,
    description:
      'Remaining units. Pass null to go back to untracked/unlimited stock.',
  })
  @IsOptional()
  @IsInt()
  @Min(0)
  stockCount?: number | null;
  @ApiProperty({
    required: false,
    nullable: true,
    description:
      '₱ promo price, up to 2dp, as a string. Must be less than `price`. ' +
      'Pass null to clear the promo.',
  })
  @IsOptional()
  @Matches(PRICE_REGEX, { message: PRICE_MESSAGE })
  promoPrice?: string | null;
  @ApiProperty({
    required: false,
    nullable: true,
    description: 'Promo window start (ISO datetime). Pass null to clear.',
  })
  @IsOptional()
  @IsISO8601()
  promoStartsAt?: string | null;
  @ApiProperty({
    required: false,
    nullable: true,
    description: 'Promo window end (ISO datetime). Pass null to clear.',
  })
  @IsOptional()
  @IsISO8601()
  promoEndsAt?: string | null;
}

export class OrderLineDto {
  @ApiProperty() @IsString() @IsNotEmpty() catalogItemId!: string;
  @ApiProperty() @IsInt() @Min(1) @Max(99) quantity!: number;
}

export class PlaceOrderDto {
  @ApiProperty({ type: [OrderLineDto] })
  @IsArray()
  @ArrayMinSize(1)
  @ValidateNested({ each: true })
  @Type(() => OrderLineDto)
  lines!: OrderLineDto[];

  @ApiProperty({ required: false })
  @IsOptional()
  @IsString()
  @MaxLength(280)
  note?: string;

  @ApiProperty({ required: false, enum: OrderSlot })
  @IsOptional()
  @IsEnum(OrderSlot)
  requestedSlot?: OrderSlot;
}

export class DeclineOrderDto {
  @ApiProperty({ required: false })
  @IsOptional()
  @IsString()
  @MaxLength(280)
  reason?: string;
}
