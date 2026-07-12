import { Workbook } from 'exceljs';
import { ArrearsReport } from './dto/arrears.dto';
import { PnlReport } from './dto/pnl.dto';
import { RevenueReport } from './dto/revenue.dto';
import { renderArrearsXlsx, renderPnlXlsx, renderRevenueXlsx } from './reports-xlsx';

async function loadSheet(buffer: Buffer, name: string) {
  const wb = new Workbook();
  await wb.xlsx.load(buffer);
  const sheet = wb.getWorksheet(name);
  if (!sheet) throw new Error(`sheet ${name} not found`);
  return sheet;
}

const ARREARS: ArrearsReport = {
  totals: {
    byBucket: { b1_30: '500.00', b31_60: '0.00', b61_90: '0.00', b90: '1500.00' },
    total: '2000.00',
  },
  houses: [
    {
      houseId: 'h1',
      houseName: 'Sunrise House',
      totals: {
        byBucket: { b1_30: '500.00', b31_60: '0.00', b61_90: '0.00', b90: '1500.00' },
        total: '2000.00',
      },
      tenants: [
        {
          tenancyId: 't1',
          tenantName: 'Tina Tenant',
          movedOut: false,
          totals: {
            byBucket: { b1_30: '500.00', b31_60: '0.00', b61_90: '0.00', b90: '1500.00' },
            total: '2000.00',
          },
          bills: [
            { billId: 'b1', type: 'RENT', dueDate: '2026-03-15T00:00:00.000Z', daysPastDue: 100, bucket: 'b90', remaining: '1500.00' },
          ],
        },
        {
          tenancyId: 't9',
          tenantName: null,
          movedOut: true,
          totals: { byBucket: { b1_30: '0.00', b31_60: '0.00', b61_90: '0.00', b90: '300.00' }, total: '300.00' },
          bills: [
            { billId: 'b3', type: 'EXTRA', dueDate: '2026-02-01T00:00:00.000Z', daysPastDue: 143, bucket: 'b90', remaining: '300.00' },
          ],
        },
      ],
    },
  ],
};

describe('renderArrearsXlsx', () => {
  it('produces a non-empty workbook buffer with the "Arrears aging" sheet', async () => {
    const buffer = await renderArrearsXlsx(ARREARS);
    expect(Buffer.isBuffer(buffer)).toBe(true);
    expect(buffer.length).toBeGreaterThan(0);
    const sheet = await loadSheet(buffer, 'Arrears aging');
    expect(sheet.getRow(1).getCell(1).value).toBe('House');
  });

  it('emits one row per overdue bill plus a bold TOTAL row', async () => {
    const buffer = await renderArrearsXlsx(ARREARS);
    const sheet = await loadSheet(buffer, 'Arrears aging');
    // header (1) + 2 bills (2 tenants x their bills) + TOTAL row
    expect(sheet.rowCount).toBe(4);
    const row2 = sheet.getRow(2);
    expect(row2.getCell(1).value).toBe('Sunrise House');
    expect(row2.getCell(2).value).toBe('Tina Tenant');
    expect(row2.getCell(3).value).toBe(false);
    expect(row2.getCell(7).value).toBe('b90');
    expect(row2.getCell(8).value).toBe(1500);

    const totalRow = sheet.getRow(4);
    expect(totalRow.getCell(1).value).toBe('TOTAL');
    expect(totalRow.getCell(8).value).toBe(2000);
    expect(totalRow.font?.bold).toBe(true);
  });

  it("renders a null tenant name as an empty string cell", async () => {
    const buffer = await renderArrearsXlsx(ARREARS);
    const sheet = await loadSheet(buffer, 'Arrears aging');
    const row3 = sheet.getRow(3);
    expect(row3.getCell(2).value).toBe('');
    expect(row3.getCell(3).value).toBe(true);
  });

  it('an empty report still produces header + TOTAL row only', async () => {
    const empty: ArrearsReport = {
      totals: { byBucket: { b1_30: '0.00', b31_60: '0.00', b61_90: '0.00', b90: '0.00' }, total: '0.00' },
      houses: [],
    };
    const buffer = await renderArrearsXlsx(empty);
    const sheet = await loadSheet(buffer, 'Arrears aging');
    expect(sheet.rowCount).toBe(2);
    expect(sheet.getRow(2).getCell(8).value).toBe(0);
  });
});

const REVENUE: RevenueReport = {
  period: { from: '2026-06-01', to: '2026-06-30' },
  houseId: null,
  months: [{ month: '2026-06', revenue: '5000.00', occupancyRate: 0.5 }],
  totals: { revenue: '5000.00' },
  houses: [
    {
      houseId: 'h1',
      houseName: 'Sunrise House',
      months: [{ month: '2026-06', revenue: '5000.00' }],
      total: '5000.00',
    },
  ],
};

describe('renderRevenueXlsx', () => {
  it('produces a non-empty workbook with the "Revenue" sheet', async () => {
    const buffer = await renderRevenueXlsx(REVENUE);
    const sheet = await loadSheet(buffer, 'Revenue');
    expect(sheet.getRow(1).getCell(1).value).toBe('House');
  });

  it('emits one row per house-month plus a bold TOTAL row per month with occupancy', async () => {
    const buffer = await renderRevenueXlsx(REVENUE);
    const sheet = await loadSheet(buffer, 'Revenue');
    // header + 1 house-month row + 1 TOTAL-month row
    expect(sheet.rowCount).toBe(3);
    const houseRow = sheet.getRow(2);
    expect(houseRow.getCell(1).value).toBe('Sunrise House');
    expect(houseRow.getCell(3).value).toBe(5000);
    expect(houseRow.getCell(4).value).toBeNull();

    const totalRow = sheet.getRow(3);
    expect(totalRow.getCell(1).value).toBe('TOTAL');
    expect(totalRow.getCell(3).value).toBe(5000);
    expect(totalRow.getCell(4).value).toBe(0.5);
    expect(totalRow.font?.bold).toBe(true);
  });
});

const PNL: PnlReport = {
  period: { from: '2026-06-01', to: '2026-06-30' },
  houseId: null,
  months: [
    {
      month: '2026-06',
      revenue: '5000.00',
      expenses: '1200.00',
      net: '3800.00',
      expensesByCategory: [
        { category: 'REPAIRS' as any, amount: '0.00' },
        { category: 'UTILITIES' as any, amount: '1200.00' },
        { category: 'SUPPLIES' as any, amount: '0.00' },
        { category: 'TAXES' as any, amount: '0.00' },
        { category: 'OTHER' as any, amount: '0.00' },
      ],
    },
  ],
  totals: { revenue: '5000.00', expenses: '1200.00', net: '3800.00' },
  houses: [
    {
      houseId: 'h1',
      houseName: 'Sunrise House',
      months: [
        {
          month: '2026-06',
          revenue: '5000.00',
          expenses: '1200.00',
          net: '3800.00',
          expensesByCategory: [
            { category: 'REPAIRS' as any, amount: '0.00' },
            { category: 'UTILITIES' as any, amount: '1200.00' },
            { category: 'SUPPLIES' as any, amount: '0.00' },
            { category: 'TAXES' as any, amount: '0.00' },
            { category: 'OTHER' as any, amount: '0.00' },
          ],
        },
      ],
      totals: { revenue: '5000.00', expenses: '1200.00', net: '3800.00' },
    },
  ],
};

describe('renderPnlXlsx', () => {
  it('produces a non-empty workbook with the "Profit & loss" sheet and category columns', async () => {
    const buffer = await renderPnlXlsx(PNL);
    const sheet = await loadSheet(buffer, 'Profit & loss');
    const headerValues = (sheet.getRow(1).values as unknown[]).slice(1);
    expect(headerValues).toEqual([
      'House',
      'Month',
      'Revenue',
      'Repairs',
      'Utilities',
      'Supplies',
      'Taxes',
      'Other',
      'Expenses',
      'Net',
    ]);
  });

  it('emits one row per house-month plus a bold TOTAL row per month, with category breakdown', async () => {
    const buffer = await renderPnlXlsx(PNL);
    const sheet = await loadSheet(buffer, 'Profit & loss');
    expect(sheet.rowCount).toBe(3);
    const houseRow = sheet.getRow(2);
    expect(houseRow.getCell(1).value).toBe('Sunrise House');
    expect(houseRow.getCell(3).value).toBe(5000); // revenue
    expect(houseRow.getCell(5).value).toBe(1200); // utilities column
    expect(houseRow.getCell(9).value).toBe(1200); // expenses
    expect(houseRow.getCell(10).value).toBe(3800); // net

    const totalRow = sheet.getRow(3);
    expect(totalRow.getCell(1).value).toBe('TOTAL');
    expect(totalRow.font?.bold).toBe(true);
    expect(totalRow.getCell(10).value).toBe(3800);
  });
});
