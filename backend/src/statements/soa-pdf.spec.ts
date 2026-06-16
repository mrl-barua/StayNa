import { renderSoaPdf } from './soa-pdf';
import type { StatementData } from './statements.service';

const DATA: StatementData = {
  house: { name: 'Sunrise', address: '123 Mabini St' },
  ownerName: 'Owner',
  tenantName: 'Maria Santos',
  roomName: 'Room 1',
  period: { from: '2026-01-01', to: '2026-06-30' },
  openingBalance: '0.00',
  entries: [
    {
      date: '2026-01-05',
      description: 'Monthly rent — Jan 2026',
      charge: '8000.00',
      payment: null,
      balance: '8000.00',
    },
    {
      date: '2026-01-10',
      description: 'Payment received',
      charge: null,
      payment: '8000.00',
      balance: '0.00',
    },
  ],
  totals: { charges: '8000.00', payments: '8000.00' },
  closingBalance: '0.00',
  memos: {
    depositHeld: '5000.00',
    advanceHeld: '0.00',
    pending: { count: 0, total: '0.00' },
  },
  generatedAt: '2026-06-15T00:00:00.000Z',
};

describe('renderSoaPdf', () => {
  it('produces a non-empty PDF buffer', async () => {
    const buffer = await renderSoaPdf(DATA);
    expect(Buffer.isBuffer(buffer)).toBe(true);
    expect(buffer.length).toBeGreaterThan(500);
    // PDF magic header.
    expect(buffer.subarray(0, 5).toString('latin1')).toBe('%PDF-');
  });
});
