import { ArrearsReport } from './dto/arrears.dto';
import { renderArrearsPdf } from './reports-pdf';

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

const EMPTY: ArrearsReport = {
  totals: { byBucket: { b1_30: '0.00', b31_60: '0.00', b61_90: '0.00', b90: '0.00' }, total: '0.00' },
  houses: [],
};

describe('renderArrearsPdf', () => {
  it('produces a non-empty PDF buffer for a populated report', async () => {
    const buffer = await renderArrearsPdf(REPORT, '2026-06-24');
    expect(Buffer.isBuffer(buffer)).toBe(true);
    expect(buffer.length).toBeGreaterThan(500);
    expect(buffer.subarray(0, 5).toString('latin1')).toBe('%PDF-');
  });

  it('produces a valid PDF buffer for an empty report', async () => {
    const buffer = await renderArrearsPdf(EMPTY, '2026-06-24');
    expect(buffer.subarray(0, 5).toString('latin1')).toBe('%PDF-');
    expect(buffer.length).toBeGreaterThan(500);
  });
});
