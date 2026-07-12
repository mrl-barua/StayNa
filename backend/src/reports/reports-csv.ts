import { stringify } from 'csv-stringify/sync';
import { ArrearsReport } from './dto/arrears.dto';
import { PNL_CATEGORY_ORDER, PnlMonth, PnlReport } from './dto/pnl.dto';
import { RevenueReport } from './dto/revenue.dto';

const COLUMNS = [
  'House',
  'Tenant',
  'MovedOut',
  'BillType',
  'DueDate',
  'DaysPastDue',
  'Bucket',
  'Remaining',
];

const REVENUE_COLUMNS = ['House', 'Month', 'Revenue', 'OccupancyRate'];

const PNL_COLUMNS = [
  'House',
  'Month',
  'Revenue',
  ...PNL_CATEGORY_ORDER,
  'Expenses',
  'Net',
];

/**
 * Excel/Sheets execute cells starting with `=`, `+`, `-` or `@` as formulas.
 * House and tenant names are user-controlled, so a tenant named
 * "=HYPERLINK(...)" would otherwise become live spreadsheet code — prefix
 * with `'` to force plain text (the standard CSV-injection neutralization).
 */
export function csvSafe(value: string): string {
  return /^[=+\-@]/.test(value) ? `'${value}` : value;
}

/**
 * Flat CSV: one row per overdue bill (no subtotal rows). Money stays a plain
 * decimal string for spreadsheet math; an empty report yields the header alone.
 */
export function renderArrearsCsv(report: ArrearsReport): string {
  const rows: (string | number)[][] = [];
  for (const house of report.houses) {
    for (const tenant of house.tenants) {
      for (const bill of tenant.bills) {
        rows.push([
          csvSafe(house.houseName),
          csvSafe(tenant.tenantName ?? ''),
          String(tenant.movedOut),
          bill.type,
          bill.dueDate.slice(0, 10),
          bill.daysPastDue,
          bill.bucket,
          bill.remaining,
        ]);
      }
    }
  }
  return stringify(rows, { header: true, columns: COLUMNS });
}

/**
 * Flat CSV: one row per house-month plus a `TOTAL` row per month carrying the
 * overall occupancy rate (occupancy isn't computed per-house). `report.houses`
 * is always populated by the service regardless of the `houseId` filter — see
 * ReportsService.revenue — so a filtered export still shows the single house
 * plus its TOTAL row.
 */
export function renderRevenueCsv(report: RevenueReport): string {
  const rows: (string | number)[][] = [];
  for (const house of report.houses) {
    for (const m of house.months) {
      rows.push([csvSafe(house.houseName), m.month, m.revenue, '']);
    }
  }
  for (const m of report.months) {
    rows.push(['TOTAL', m.month, m.revenue, m.occupancyRate]);
  }
  return stringify(rows, { header: true, columns: REVENUE_COLUMNS });
}

/** One row's category amounts, in PNL_CATEGORY_ORDER, for renderPnlCsv/Xlsx. */
function categoryAmounts(month: PnlMonth): string[] {
  const byCategory = new Map(month.expensesByCategory.map((c) => [c.category, c.amount]));
  return PNL_CATEGORY_ORDER.map((c) => byCategory.get(c) ?? '0.00');
}

/**
 * Flat CSV: one row per house-month plus a `TOTAL` row per month, each
 * carrying revenue, the fixed category breakdown, total expenses and net
 * (mirrors renderRevenueCsv). `report.houses` is always populated by the
 * service regardless of the `houseId` filter — see ReportsService.pnl.
 */
export function renderPnlCsv(report: PnlReport): string {
  const rows: (string | number)[][] = [];
  for (const house of report.houses) {
    for (const m of house.months) {
      rows.push([
        csvSafe(house.houseName),
        m.month,
        m.revenue,
        ...categoryAmounts(m),
        m.expenses,
        m.net,
      ]);
    }
  }
  for (const m of report.months) {
    rows.push(['TOTAL', m.month, m.revenue, ...categoryAmounts(m), m.expenses, m.net]);
  }
  return stringify(rows, { header: true, columns: PNL_COLUMNS });
}
