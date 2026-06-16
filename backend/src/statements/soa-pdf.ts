import PdfPrinterImport from 'pdfmake';
import type {
  Content,
  TDocumentDefinitions,
} from 'pdfmake/interfaces';
import type { StatementData } from './statements.service';

// pdfmake's Node entry exports the PdfPrinter constructor, but its bundled
// types don't describe it as constructable — model the slice we use.
interface PdfKitDoc {
  on(event: 'data', cb: (chunk: Buffer) => void): void;
  on(event: 'end', cb: () => void): void;
  on(event: 'error', cb: (err: Error) => void): void;
  end(): void;
}
type PdfPrinterCtor = new (fonts: Record<string, unknown>) => {
  createPdfKitDocument(def: TDocumentDefinitions): PdfKitDoc;
};
const PdfPrinter = PdfPrinterImport as unknown as PdfPrinterCtor;

// Standard AFM fonts — no TTF bundling. (Note: the ₱ glyph isn't in the
// standard WinAnsi encoding, so amounts are rendered with the "PHP" code.)
const printer = new PdfPrinter({
  Helvetica: {
    normal: 'Helvetica',
    bold: 'Helvetica-Bold',
    italics: 'Helvetica-Oblique',
    bolditalics: 'Helvetica-BoldOblique',
  },
});

/** "1234.00" -> "PHP 1,234.00" (thousands separators, sign preserved). */
function money(amount: string): string {
  const neg = amount.startsWith('-');
  const [intPart, dec] = (neg ? amount.slice(1) : amount).split('.');
  const grouped = intPart.replace(/\B(?=(\d{3})+(?!\d))/g, ',');
  return `${neg ? '-' : ''}PHP ${grouped}.${dec ?? '00'}`;
}

function buildDoc(data: StatementData): TDocumentDefinitions {
  const body: Content[][] = [
    [
      { text: 'Date', style: 'th' },
      { text: 'Description', style: 'th' },
      { text: 'Charges', style: 'th', alignment: 'right' },
      { text: 'Payments', style: 'th', alignment: 'right' },
      { text: 'Balance', style: 'th', alignment: 'right' },
    ],
    [
      { text: data.period.from, color: '#888888' },
      { text: 'Opening balance', italics: true },
      { text: '' },
      { text: '' },
      { text: money(data.openingBalance), alignment: 'right', bold: true },
    ],
    ...data.entries.map((e): Content[] => [
      { text: e.date },
      { text: e.description },
      { text: e.charge ? money(e.charge) : '', alignment: 'right' },
      { text: e.payment ? money(e.payment) : '', alignment: 'right' },
      { text: money(e.balance), alignment: 'right' },
    ]),
    [
      { text: '' },
      { text: 'Closing balance', bold: true },
      { text: money(data.totals.charges), alignment: 'right', bold: true },
      { text: money(data.totals.payments), alignment: 'right', bold: true },
      { text: money(data.closingBalance), alignment: 'right', bold: true },
    ],
  ];

  const memos: string[] = [
    `Deposit held: ${money(data.memos.depositHeld)}`,
    `Advance held: ${money(data.memos.advanceHeld)}`,
  ];
  if (data.memos.pending.count > 0) {
    memos.push(
      `${money(data.memos.pending.total)} across ${data.memos.pending.count} payment(s) awaiting review (not yet applied)`,
    );
  }

  return {
    defaultStyle: { font: 'Helvetica', fontSize: 9 },
    pageMargins: [40, 56, 40, 48],
    header: {
      text: 'StayNa — Statement of Account',
      margin: [40, 22, 40, 0],
      fontSize: 8,
      color: '#888888',
    },
    footer: (page: number, count: number): Content => ({
      text: `Generated ${data.generatedAt} · Page ${page} of ${count}`,
      alignment: 'center',
      fontSize: 7,
      color: '#888888',
      margin: [0, 18, 0, 0],
    }),
    content: [
      { text: data.house.name, style: 'h1' },
      { text: data.house.address, color: '#666666', margin: [0, 0, 0, 14] },
      {
        columns: [
          [
            { text: 'TENANT', style: 'label' },
            { text: data.tenantName },
            { text: 'ROOM', style: 'label', margin: [0, 6, 0, 0] },
            { text: data.roomName },
          ],
          [
            { text: 'OWNER', style: 'label' },
            { text: data.ownerName },
            { text: 'PERIOD', style: 'label', margin: [0, 6, 0, 0] },
            { text: `${data.period.from} to ${data.period.to}` },
          ],
        ],
        margin: [0, 0, 0, 16],
      },
      {
        table: { headerRows: 1, widths: [58, '*', 72, 72, 78], body },
        layout: 'lightHorizontalLines',
      },
      { text: 'NOTES', style: 'label', margin: [0, 16, 0, 4] },
      { ul: memos, fontSize: 8, color: '#666666' },
    ],
    styles: {
      h1: { fontSize: 16, bold: true },
      th: { bold: true, fontSize: 9, fillColor: '#f2f2f2' },
      label: { fontSize: 7, bold: true, color: '#999999' },
    },
  };
}

/** Render a statement to a PDF buffer. */
export function renderSoaPdf(data: StatementData): Promise<Buffer> {
  const pdf = printer.createPdfKitDocument(buildDoc(data));
  return new Promise<Buffer>((resolve, reject) => {
    const chunks: Buffer[] = [];
    pdf.on('data', (chunk: Buffer) => chunks.push(chunk));
    pdf.on('end', () => resolve(Buffer.concat(chunks)));
    pdf.on('error', reject);
    pdf.end();
  });
}
