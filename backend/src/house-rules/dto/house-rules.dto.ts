import { ApiProperty, ApiPropertyOptional } from '@nestjs/swagger';
import {
  ArrayNotEmpty,
  IsArray,
  IsNotEmpty,
  IsOptional,
  IsString,
  IsUUID,
  MaxLength,
} from 'class-validator';

export class CreateHouseRuleDto {
  @ApiProperty({ example: 'Quiet hours' })
  @IsString()
  @IsNotEmpty()
  @MaxLength(120)
  title!: string;

  @ApiProperty({
    example: 'No loud music or noise from 10 PM to 6 AM.',
    description: 'The rule text tenants read.',
  })
  @IsString()
  @IsNotEmpty()
  @MaxLength(2000)
  body!: string;
}

export class UpdateHouseRuleDto {
  @ApiPropertyOptional({ example: 'Quiet hours' })
  @IsOptional()
  @IsString()
  @IsNotEmpty()
  @MaxLength(120)
  title?: string;

  @ApiPropertyOptional({ example: 'No loud music or noise from 10 PM to 6 AM.' })
  @IsOptional()
  @IsString()
  @IsNotEmpty()
  @MaxLength(2000)
  body?: string;
}

export class ReorderHouseRulesDto {
  @ApiProperty({
    description:
      "Every rule id of the house in the desired display order — sortOrder " +
      'is rewritten to the array index. Must contain exactly the house’s ' +
      'rules, no more, no less.',
    type: [String],
  })
  @IsArray()
  @ArrayNotEmpty()
  @IsUUID(undefined, { each: true })
  ruleIds!: string[];
}
