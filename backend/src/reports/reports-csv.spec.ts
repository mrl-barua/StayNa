import { ArrearsReport } from './dto/arrears.dto';
import { renderArrearsCsv } from './reports-csv';

const EMPTY_BUCKETS = { b1_30: '0.00', b31_60: '0.00', b61_90: '0.00', b90: '0.00' };

const REPORT: ArrearsReport = {
  totals: { byBucket: { b1_30: '500.00', b31_60: '0.00', b61_90: '0.00', b90: '1500.00' }, total: '2000.00' },
  houses: [
    {
      houseId: 'h1',
      houseName: 'Sunrise House',
      totals: { byBucket: { b1_30: '500.00', b31_60: '0.00', b61_90: '0.00', b90: '1500.00' }, total: '2000.00' },
      tenants: [
        {
          tenancyId: 't1',
          tenantName: 'Tina Tenant',
          movedOut: false,
          totals: { byBucket: { b1_30: '500.00', b31_60: '0.00', b61_90: '0.00', b90: '1500.00' }, total: '2000.00' },
          bills: [
            { billId: 'b1', type: 'RENT', dueDate: '2026-03-15T00:00:00.000Z', daysPastDue: 100, bucket: 'b90', remaining: '1500.00' },
            { billId: 'b2', type: 'RENT', dueDate: '2026-05-25T00:00:00.000Z', daysPastDue: 13, bucket: 'b1_30', remaining: '500.00' },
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

const HEADER = 'House,Tenant,MovedOut,BillType,DueDate,DaysPastDue,Bucket,Remaining';

describe('renderArrearsCsv', () => {
  it('emits the exact header row first', () => {
    const lines = renderArrearsCsv(REPORT).trim().split('\n');
    expect(lines[0]).toBe(HEADER);
  });

  it('emits one row per overdue bill', () => {
    const lines = renderArrearsCsv(REPORT).trim().split('\n');
    expect(lines).toHaveLength(1 + 3); // header + 3 bills
  });

  it('formats fields: YYYY-MM-DD due date, true/false movedOut, plain remaining, bucket key', () => {
    const lines = renderArrearsCsv(REPORT).trim().split('\n');
    expect(lines[1]).toBe('Sunrise House,Tina Tenant,false,RENT,2026-03-15,100,b90,1500.00');
  });

  it('renders a null tenant name as an empty field and movedOut true', () => {
    const row = renderArrearsCsv(REPORT).trim().split('\n')[3];
    expect(row).toBe('Sunrise House,,true,EXTRA,2026-02-01,143,b90,300.00');
  });

  it('returns the header row only for an empty report', () => {
    const empty: ArrearsReport = { totals: { byBucket: EMPTY_BUCKETS, total: '0.00' }, houses: [] };
    const lines = renderArrearsCsv(empty).trim().split('\n');
    expect(lines).toEqual([HEADER]);
  });
});
