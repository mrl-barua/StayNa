import { ApiProperty } from '@nestjs/swagger';
import {
  IsEmail,
  IsNotEmpty,
  IsOptional,
  IsString,
  MaxLength,
} from 'class-validator';

/**
 * Public waitlist submission. The global ValidationPipe runs `whitelist: true`,
 * so unknown fields are stripped; the `@MaxLength` caps bound stored PII and the
 * request size (defense-in-depth for an unauthenticated, abuse-prone endpoint).
 */
export class CreateWaitlistLeadDto {
  @ApiProperty({ example: 'Maria Santos', maxLength: 120 })
  @IsString()
  @IsNotEmpty()
  @MaxLength(120)
  name!: string;

  @ApiProperty({ example: 'maria@example.com', maxLength: 200 })
  @IsEmail()
  @MaxLength(200)
  email!: string;

  @ApiProperty({
    example: 'Sunrise Boarding House, Mabini Annex',
    maxLength: 120,
    description: 'Free-text description of the houses the lead manages',
  })
  @IsString()
  @IsNotEmpty()
  @MaxLength(120)
  houses!: string;

  @ApiProperty({ required: false, maxLength: 2000 })
  @IsOptional()
  @IsString()
  @MaxLength(2000)
  message?: string;
}
