import { ApiPropertyOptional } from '@nestjs/swagger';
import { IsDateString, IsOptional, IsUUID, Matches } from 'class-validator';

/**
 * `GET /reports/revenue` query. Both dates are optional plain YYYY-MM-DD
 * (Manila calendar date), like OwnerBillsQueryDto/statements' parseDate —
 * an offset datetime would silently shift the Manila month a payment lands
 * in. Missing `from`/`to` default to a trailing-12-month window ending today
 * (see ReportsService.revenue). `houseId` scopes to one of the caller's
 * houses and drops the per-house breakdown from the plain JSON response.
 */
export class RevenueQueryDto {
  @ApiPropertyOptional({
    example: '2025-08-01',
    description:
      'Start of range — plain YYYY-MM-DD (Manila calendar date). Whole ' +
      "months are always returned, so this snaps to its month's start. " +
      'Defaults to 11 months before `to`.',
  })
  @IsOptional()
  @Matches(/^\d{4}-\d{2}-\d{2}$/, {
    message: 'from must be a plain YYYY-MM-DD date (no time or timezone)',
  })
  @IsDateString(
    { strict: true },
    { message: 'from must be a valid calendar date' },
  )
  from?: string;

  @ApiPropertyOptional({
    example: '2026-07-31',
    description:
      'End of range — plain YYYY-MM-DD (Manila calendar date). Defaults to today.',
  })
  @IsOptional()
  @Matches(/^\d{4}-\d{2}-\d{2}$/, {
    message: 'to must be a plain YYYY-MM-DD date (no time or timezone)',
  })
  @IsDateString(
    { strict: true },
    { message: 'to must be a valid calendar date' },
  )
  to?: string;

  @ApiPropertyOptional({
    description:
      "Only this house's revenue/occupancy (scoped to the caller's houses) " +
      '— a foreign houseId simply matches nothing. Omits the `houses` ' +
      'per-house breakdown from the plain JSON response (redundant with a ' +
      'single house selected).',
  })
  @IsOptional()
  @IsUUID()
  houseId?: string;
}

/** One month of the requested range's revenue + occupancy trend. */
export interface RevenueMonth {
  /** YYYY-MM */
  month: string;
  /** Accepted-payment total for the month, fixed 2dp decimal string. */
  revenue: string;
  /** Active tenancy-months vs total room capacity, 0..1. */
  occupancyRate: number;
}

export interface RevenueHouseMonth {
  /** YYYY-MM */
  month: string;
  revenue: string;
}

export interface RevenueHouseBreakdown {
  houseId: string;
  houseName: string;
  months: RevenueHouseMonth[];
  total: string;
}

export interface RevenueReport {
  /** The resolved whole-month range actually reported (YYYY-MM-DD bounds). */
  period: { from: string; to: string };
  /** Echoes the `houseId` filter, or null when unfiltered. */
  houseId: string | null;
  /** Overall trend — all of the caller's houses, or just `houseId` if set. */
  months: RevenueMonth[];
  totals: { revenue: string };
  /**
   * Per-house revenue breakdown (always populated by the service; the plain
   * JSON controller route strips this when `houseId` was supplied — see
   * ReportsController.revenue). CSV/XLSX exports always render it.
   */
  houses: RevenueHouseBreakdown[];
}
