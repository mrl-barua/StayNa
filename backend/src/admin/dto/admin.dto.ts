import { ApiProperty, ApiPropertyOptional } from '@nestjs/swagger';
import { OrderStatus, Tier } from '@prisma/client';
import { Type } from 'class-transformer';
import {
  IsDateString,
  IsEmail,
  IsEnum,
  IsInt,
  IsNotEmpty,
  IsOptional,
  IsString,
  Max,
  MaxLength,
  Min,
  ValidateIf,
} from 'class-validator';
import { CursorPageQueryDto } from '../../common/pagination';

/** Owners-list `status` filter: maps to `User.active` (ACTIVE ⇔ true). */
export enum OwnerStatusFilter {
  ACTIVE = 'ACTIVE',
  SUSPENDED = 'SUSPENDED',
}

/** Sortable columns of the owners list (the admin UI's table headers). */
export enum OwnerSortField {
  name = 'name',
  tier = 'tier',
  createdAt = 'createdAt',
}

export enum SortOrder {
  asc = 'asc',
  desc = 'desc',
}

export class CreateOwnerDto {
  @ApiProperty({ example: 'Juan Dela Cruz', maxLength: 120 })
  @IsString()
  @IsNotEmpty()
  @MaxLength(120)
  name!: string;

  @ApiProperty({ example: 'owner@example.com', maxLength: 200 })
  @IsEmail()
  @MaxLength(200)
  email!: string;

  @ApiProperty({ required: false, example: '+639171234567', maxLength: 32 })
  @IsOptional()
  @IsString()
  @MaxLength(32)
  phone?: string;
}

/**
 * Admin creates another admin account (development-only self-service; the
 * very first admin is still bootstrapped via the `create-admin` CLI). No
 * phone field — mirrors CreateOwnerDto minus the fields owners have that
 * admins don't.
 */
export class CreateAdminDto {
  @ApiProperty({ example: 'Jane Admin', maxLength: 120 })
  @IsString()
  @IsNotEmpty()
  @MaxLength(120)
  name!: string;

  @ApiProperty({ example: 'admin@example.com', maxLength: 200 })
  @IsEmail()
  @MaxLength(200)
  email!: string;
}

/**
 * Admin edits an owner's profile fields. All fields optional (send only what
 * changed); `phone: null` clears the stored phone. Email conflicts surface as
 * 409 so the admin UI can show "already registered" inline.
 */
export class UpdateOwnerDto {
  @ApiPropertyOptional({ example: 'Juan Dela Cruz', maxLength: 120 })
  @IsOptional()
  @IsString()
  @IsNotEmpty()
  @MaxLength(120)
  name?: string;

  @ApiPropertyOptional({ example: 'owner@example.com', maxLength: 200 })
  @IsOptional()
  @IsEmail()
  @MaxLength(200)
  email?: string;

  @ApiPropertyOptional({
    example: '+639171234567',
    maxLength: 32,
    nullable: true,
    description: 'New phone; null clears it.',
  })
  @IsOptional()
  @ValidateIf((o: UpdateOwnerDto) => o.phone !== null)
  @IsString()
  @MaxLength(32)
  phone?: string | null;
}

/**
 * Admin sets an owner's paid tier and/or records the offline payment's
 * paid-through date. Both fields optional so the admin can bump the tier and
 * record payment independently. `tierPaidThru: null` clears the date (e.g. on
 * downgrade to FREE). At least one field must be present.
 */
export class SetSubscriptionDto {
  @ApiProperty({ required: false, enum: Tier, example: Tier.STANDARD })
  @IsOptional()
  @IsEnum(Tier)
  tier?: Tier;

  @ApiProperty({
    required: false,
    nullable: true,
    example: '2026-12-31',
    description: 'Date the offline payment covers through; null to clear.',
  })
  @IsOptional()
  @ValidateIf((o: SetSubscriptionDto) => o.tierPaidThru !== null)
  @IsDateString()
  tierPaidThru?: string | null;
}

/**
 * Search + filters + sort + pagination for the owners list. `search` matches
 * name/email (case-insensitive `contains`); `status`/`tier` narrow the table;
 * `sort`+`order` mirror the admin UI's sortable headers (default: newest
 * first). Page is 1-based; limit is capped so a stray value can't pull the
 * whole table.
 */
export class ListOwnersQueryDto {
  @ApiPropertyOptional({ example: 'juan', description: 'Match name or email.' })
  @IsOptional()
  @IsString()
  search?: string;

  @ApiPropertyOptional({
    enum: OwnerStatusFilter,
    description: 'ACTIVE = active accounts, SUSPENDED = deactivated.',
  })
  @IsOptional()
  @IsEnum(OwnerStatusFilter)
  status?: OwnerStatusFilter;

  @ApiPropertyOptional({ enum: Tier })
  @IsOptional()
  @IsEnum(Tier)
  tier?: Tier;

  @ApiPropertyOptional({
    enum: OwnerSortField,
    default: OwnerSortField.createdAt,
  })
  @IsOptional()
  @IsEnum(OwnerSortField)
  sort?: OwnerSortField;

  @ApiPropertyOptional({ enum: SortOrder, default: SortOrder.desc })
  @IsOptional()
  @IsEnum(SortOrder)
  order?: SortOrder;

  @ApiPropertyOptional({ example: 1, minimum: 1, default: 1 })
  @IsOptional()
  @Type(() => Number)
  @IsInt()
  @Min(1)
  page?: number;

  @ApiPropertyOptional({ example: 20, minimum: 1, maximum: 100, default: 20 })
  @IsOptional()
  @Type(() => Number)
  @IsInt()
  @Min(1)
  @Max(100)
  limit?: number;
}

/**
 * Waitlist-list `status` filter. Not a Prisma enum — a lead's status is derived
 * from `handledAt` (PENDING ⇔ null); ALL skips the filter entirely.
 */
export enum WaitlistStatusFilter {
  PENDING = 'PENDING',
  HANDLED = 'HANDLED',
  ALL = 'ALL',
}

/**
 * Status filter + pagination for the access-requests (waitlist leads) list.
 * Defaults to the actionable PENDING ones, newest first; page is 1-based and
 * limit is capped like the owners list.
 */
export class ListWaitlistQueryDto {
  @ApiPropertyOptional({
    enum: WaitlistStatusFilter,
    default: WaitlistStatusFilter.PENDING,
    description: 'PENDING = not yet handled; ALL lists both.',
  })
  @IsOptional()
  @IsEnum(WaitlistStatusFilter)
  status?: WaitlistStatusFilter;

  @ApiPropertyOptional({ example: 1, minimum: 1, default: 1 })
  @IsOptional()
  @Type(() => Number)
  @IsInt()
  @Min(1)
  page?: number;

  @ApiPropertyOptional({ example: 20, minimum: 1, maximum: 100, default: 20 })
  @IsOptional()
  @Type(() => Number)
  @IsInt()
  @Min(1)
  @Max(100)
  limit?: number;
}

/**
 * Support lookup of one invite code by its literal code string. Normalization
 * (trim + upper-case) happens in the service, same as registration.
 */
export class LookupInviteCodeQueryDto {
  @ApiProperty({ example: 'AB12CD34', maxLength: 64 })
  @IsString()
  @IsNotEmpty()
  @MaxLength(64)
  code!: string;
}

/** Pagination + optional target filter for the audit log (newest first). */
export class ListAuditLogsQueryDto {
  @ApiPropertyOptional({
    description: 'Only entries whose targetId equals this value.',
  })
  @IsOptional()
  @IsString()
  targetId?: string;

  @ApiPropertyOptional({ example: 1, minimum: 1, default: 1 })
  @IsOptional()
  @Type(() => Number)
  @IsInt()
  @Min(1)
  page?: number;

  @ApiPropertyOptional({ example: 50, minimum: 1, maximum: 100, default: 50 })
  @IsOptional()
  @Type(() => Number)
  @IsInt()
  @Min(1)
  @Max(100)
  limit?: number;
}

/**
 * Support-facing ordering visibility for one owner (read-only): optional
 * OrderStatus filter (validated against the real enum, including REFUNDED)
 * on top of the shared cursor-page params (limit/cursor).
 */
export class ListOwnerOrdersQueryDto extends CursorPageQueryDto {
  @ApiPropertyOptional({ enum: OrderStatus })
  @IsOptional()
  @IsEnum(OrderStatus)
  status?: OrderStatus;
}
