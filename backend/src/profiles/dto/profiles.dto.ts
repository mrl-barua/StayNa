import { ApiProperty } from '@nestjs/swagger';
import { IsNotEmpty, IsOptional, IsString } from 'class-validator';

/**
 * Self-service profile edit (owner OR tenant). Only name/phone are editable
 * here; the photo arrives as @UploadedFile, and email is never editable.
 */
export class UpdateOwnProfileDto {
  @ApiProperty({ required: false, example: 'Maria Santos' })
  @IsOptional()
  @IsString()
  @IsNotEmpty()
  name?: string;

  @ApiProperty({ required: false, example: '+63 917 123 4567' })
  @IsOptional()
  @IsString()
  phone?: string;
}

/**
 * Owner-managed fields entered for a tenant (collected on paper). These are
 * private — visible only to the tenant's owner and admin.
 */
export class UpdateTenantProfileDto {
  @ApiProperty({ required: false, example: '123 Mabini St, Quezon City' })
  @IsOptional()
  @IsString()
  permanentAddress?: string;

  @ApiProperty({ required: false, example: 'Drivers License' })
  @IsOptional()
  @IsString()
  idType?: string;

  @ApiProperty({ required: false, example: 'N01-23-456789' })
  @IsOptional()
  @IsString()
  idNumber?: string;
}
