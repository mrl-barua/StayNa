import { ApiPropertyOptional } from '@nestjs/swagger';
import { ExpenseCategory } from '@prisma/client';
import { IsDateString, IsOptional, IsUUID, Matches } from 'class-validator';

/**
 * `GET /reports/pnl` query. Same shape/semantics as RevenueQueryDto: both
 * dates optional plain YYYY-MM-DD (Manila calendar date), missing `from`/`to`
 * default to a trailing-12-month window ending today (see ReportsService.pnl),
 * `houseId` scopes to one of the caller's houses and drops the per-house
 * breakdown from the plain JSON response.
 */
export class PnlQueryDto {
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
    description: 'End of range — plain YYYY-MM-DD (Manila calendar date). Defaults to today.',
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
      "Only this house's revenue/expenses/net (scoped to the caller's houses) " +
      '— a foreign houseId simply matches nothing. Omits the `houses` ' +
      'per-house breakdown from the plain JSON response.',
  })
  @IsOptional()
  @IsUUID()
  houseId?: string;
}

/** One category's expense total for a month (always all 5 categories, zero-filled). */
export interface PnlCategoryAmount {
  category: ExpenseCategory;
  amount: string;
}

/** Fixed rendering order for expensesByCategory (CSV/XLSX columns rely on this). */
export const PNL_CATEGORY_ORDER: ExpenseCategory[] = [
  ExpenseCategory.REPAIRS,
  ExpenseCategory.UTILITIES,
  ExpenseCategory.SUPPLIES,
  ExpenseCategory.TAXES,
  ExpenseCategory.OTHER,
];

export interface PnlMonth {
  /** YYYY-MM */
  month: string;
  revenue: string;
  expenses: string;
  net: string;
  expensesByCategory: PnlCategoryAmount[];
}

export interface PnlHouseBreakdown {
  houseId: string;
  houseName: string;
  months: PnlMonth[];
  totals: { revenue: string; expenses: string; net: string };
}

export interface PnlReport {
  /** The resolved whole-month range actually reported (YYYY-MM-DD bounds). */
  period: { from: string; to: string };
  /** Echoes the `houseId` filter, or null when unfiltered. */
  houseId: string | null;
  /** Overall trend — all of the caller's houses, or just `houseId` if set. */
  months: PnlMonth[];
  totals: { revenue: string; expenses: string; net: string };
  /**
   * Per-house breakdown (always populated by the service; the plain JSON
   * controller route strips this when `houseId` was supplied — mirrors
   * ReportsController.revenue). CSV/XLSX exports always render it.
   */
  houses: PnlHouseBreakdown[];
}
