import { ApiProperty } from '@nestjs/swagger';
import { BrandPreset } from '@prisma/client';
import { IsEnum, IsOptional, Matches } from 'class-validator';

export class UpdateBrandingDto {
  @ApiProperty({ enum: BrandPreset, example: BrandPreset.JAPANESE })
  @IsEnum(BrandPreset)
  preset!: BrandPreset;

  @ApiProperty({
    required: false,
    nullable: true,
    example: '#BC002D',
    description:
      'Custom accent as #RRGGBB. Null clears it (revert to the preset accent). ' +
      'The pressed/hover shade is derived on the client and never stored.',
  })
  // @IsOptional skips validation when the value is null or undefined, so an
  // explicit null is allowed (clears the accent) while a present value must
  // be a #RRGGBB hex string.
  @IsOptional()
  @Matches(/^#[0-9a-fA-F]{6}$/, { message: 'accentHex must be #RRGGBB' })
  accentHex?: string | null;
}
