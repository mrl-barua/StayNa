import { stringify } from 'csv-stringify/sync';
import { ArrearsReport } from './dto/arrears.dto';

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
          house.houseName,
          tenant.tenantName ?? '',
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
