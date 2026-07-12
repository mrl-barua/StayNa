import { Workbook } from 'exceljs';
import { ArrearsReport } from './dto/arrears.dto';
import { PNL_CATEGORY_ORDER, PnlMonth, PnlReport } from './dto/pnl.dto';
import { RevenueReport } from './dto/revenue.dto';

async function toBuffer(workbook: Workbook): Promise<Buffer> {
  const data = await workbook.xlsx.writeBuffer();
  return Buffer.from(data);
}

/**
 * One row per overdue bill (mirrors renderArrearsCsv), plus a bold TOTAL row.
 * Unlike CSV, ExcelJS writes plain strings as the String cell type — never
 * interpreted as a formula — so no csvSafe()-style escaping is needed here.
 */
export function renderArrearsXlsx(report: ArrearsReport): Promise<Buffer> {
  const workbook = new Workbook();
  const sheet = workbook.addWorksheet('Arrears aging');
  sheet.columns = [
    { header: 'House', key: 'house', width: 24 },
    { header: 'Tenant', key: 'tenant', width: 24 },
    { header: 'MovedOut', key: 'movedOut', width: 12 },
    { header: 'BillType', key: 'billType', width: 14 },
    { header: 'DueDate', key: 'dueDate', width: 12 },
    { header: 'DaysPastDue', key: 'daysPastDue', width: 14 },
    { header: 'Bucket', key: 'bucket', width: 10 },
    { header: 'Remaining', key: 'remaining', width: 14 },
  ];
  sheet.getRow(1).font = { bold: true };

  for (const house of report.houses) {
    for (const tenant of house.tenants) {
      for (const bill of tenant.bills) {
        sheet.addRow({
          house: house.houseName,
          tenant: tenant.tenantName ?? '',
          movedOut: tenant.movedOut,
          billType: bill.type,
          dueDate: bill.dueDate.slice(0, 10),
          daysPastDue: bill.daysPastDue,
          bucket: bill.bucket,
          remaining: Number(bill.remaining),
        });
      }
    }
  }
  const totalRow = sheet.addRow({ house: 'TOTAL', remaining: Number(report.totals.total) });
  totalRow.font = { bold: true };

  return toBuffer(workbook);
}

/**
 * One row per house-month, plus a bold TOTAL row per month carrying the
 * overall occupancy rate (mirrors renderRevenueCsv).
 */
export function renderRevenueXlsx(report: RevenueReport): Promise<Buffer> {
  const workbook = new Workbook();
  const sheet = workbook.addWorksheet('Revenue');
  sheet.columns = [
    { header: 'House', key: 'house', width: 24 },
    { header: 'Month', key: 'month', width: 10 },
    { header: 'Revenue', key: 'revenue', width: 14 },
    { header: 'OccupancyRate', key: 'occupancyRate', width: 16 },
  ];
  sheet.getRow(1).font = { bold: true };

  for (const house of report.houses) {
    for (const m of house.months) {
      sheet.addRow({ house: house.houseName, month: m.month, revenue: Number(m.revenue) });
    }
  }
  for (const m of report.months) {
    const row = sheet.addRow({
      house: 'TOTAL',
      month: m.month,
      revenue: Number(m.revenue),
      occupancyRate: m.occupancyRate,
    });
    row.font = { bold: true };
  }

  return toBuffer(workbook);
}

/** Category key -> amount for one PnlMonth, keyed like the sheet's column keys. */
function categoryRow(month: PnlMonth): Record<string, number> {
  const byCategory = new Map(month.expensesByCategory.map((c) => [c.category, c.amount]));
  return Object.fromEntries(
    PNL_CATEGORY_ORDER.map((c) => [c.toLowerCase(), Number(byCategory.get(c) ?? '0')]),
  );
}

/**
 * One row per house-month, plus a bold TOTAL row per month, each carrying
 * revenue, the fixed category breakdown, total expenses and net (mirrors
 * renderRevenueXlsx).
 */
export function renderPnlXlsx(report: PnlReport): Promise<Buffer> {
  const workbook = new Workbook();
  const sheet = workbook.addWorksheet('Profit & loss');
  sheet.columns = [
    { header: 'House', key: 'house', width: 24 },
    { header: 'Month', key: 'month', width: 10 },
    { header: 'Revenue', key: 'revenue', width: 14 },
    ...PNL_CATEGORY_ORDER.map((c) => ({
      header: c.charAt(0) + c.slice(1).toLowerCase(),
      key: c.toLowerCase(),
      width: 14,
    })),
    { header: 'Expenses', key: 'expenses', width: 14 },
    { header: 'Net', key: 'net', width: 14 },
  ];
  sheet.getRow(1).font = { bold: true };

  for (const house of report.houses) {
    for (const m of house.months) {
      sheet.addRow({
        house: house.houseName,
        month: m.month,
        revenue: Number(m.revenue),
        ...categoryRow(m),
        expenses: Number(m.expenses),
        net: Number(m.net),
      });
    }
  }
  for (const m of report.months) {
    const row = sheet.addRow({
      house: 'TOTAL',
      month: m.month,
      revenue: Number(m.revenue),
      ...categoryRow(m),
      expenses: Number(m.expenses),
      net: Number(m.net),
    });
    row.font = { bold: true };
  }

  return toBuffer(workbook);
}
