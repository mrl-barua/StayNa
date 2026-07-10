import { ApiProperty } from '@nestjs/swagger';
import {
  IsEmail,
  IsNotEmpty,
  IsOptional,
  IsString,
  MaxLength,
  MinLength,
} from 'class-validator';

export class RegisterDto {
  @ApiProperty({ description: 'Invite code issued by the owner' })
  @IsString()
  @IsNotEmpty()
  inviteCode!: string;

  @ApiProperty()
  @IsEmail()
  email!: string;

  // Same rules as the password-lifecycle DTOs below: bcrypt only reads the
  // first 72 bytes, so cap what we accept.
  @ApiProperty({ minLength: 8, maxLength: 72 })
  @IsString()
  @MinLength(8)
  @MaxLength(72)
  password!: string;

  @ApiProperty({ maxLength: 120 })
  @IsString()
  @IsNotEmpty()
  @MaxLength(120)
  name!: string;

  @ApiProperty({ required: false, maxLength: 32 })
  @IsOptional()
  @IsString()
  @MaxLength(32)
  phone?: string;
}

export class LoginDto {
  @ApiProperty()
  @IsEmail()
  email!: string;

  @ApiProperty({ maxLength: 72 })
  @IsString()
  @IsNotEmpty()
  @MaxLength(72)
  password!: string;
}

export class RefreshDto {
  @ApiProperty()
  @IsString()
  @IsNotEmpty()
  refreshToken!: string;
}

/**
 * Optional per-device logout. With a refresh token only that session is
 * revoked; without a body every session dies (the original behavior, so
 * older clients that POST an empty body keep working).
 */
export class LogoutDto {
  @ApiProperty({
    required: false,
    description: 'Revoke only the session owning this refresh token.',
  })
  @IsOptional()
  @IsString()
  @IsNotEmpty()
  refreshToken?: string;
}

export class ChangePasswordDto {
  @ApiProperty()
  @IsString()
  @IsNotEmpty()
  currentPassword!: string;

  // Same rules as RegisterDto.password, capped at bcrypt's 72-byte limit.
  @ApiProperty({ minLength: 8, maxLength: 72 })
  @IsString()
  @MinLength(8)
  @MaxLength(72)
  newPassword!: string;
}

export class ForgotPasswordDto {
  @ApiProperty()
  @IsEmail()
  email!: string;
}

export class VerifyEmailDto {
  @ApiProperty()
  @IsEmail()
  email!: string;

  @ApiProperty({ description: '6-digit code from the verification email' })
  @IsString()
  @IsNotEmpty()
  code!: string;
}

export class ResendVerificationDto {
  @ApiProperty()
  @IsEmail()
  email!: string;
}

/**
 * Correct a typo'd registration email. Only accepted while the current email
 * is unverified, and password-confirmed so a hijacked session can't re-point
 * the account's mailbox.
 */
export class ChangeEmailDto {
  @ApiProperty()
  @IsEmail()
  newEmail!: string;

  @ApiProperty({ maxLength: 72 })
  @IsString()
  @IsNotEmpty()
  @MaxLength(72)
  password!: string;
}

/** Password confirmation for self-service account deletion. */
export class DeleteAccountDto {
  @ApiProperty({ maxLength: 72 })
  @IsString()
  @IsNotEmpty()
  @MaxLength(72)
  password!: string;
}

export class ResetPasswordDto {
  @ApiProperty()
  @IsEmail()
  email!: string;

  @ApiProperty({ description: '6-digit code from the reset email' })
  @IsString()
  @IsNotEmpty()
  code!: string;

  // Same rules as RegisterDto.password, capped at bcrypt's 72-byte limit.
  @ApiProperty({ minLength: 8, maxLength: 72 })
  @IsString()
  @MinLength(8)
  @MaxLength(72)
  newPassword!: string;
}
