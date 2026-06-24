import PdfPrinterImport from 'pdfmake';
import type { Content, TDocumentDefinitions } from 'pdfmake/interfaces';
import { ArrearsReport, ArrearsHouse, ArrearsTenant, BucketTotals } from './dto/arrears.dto';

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

const printer = new PdfPrinter({
  Helvetica: {
    normal: 'Helvetica',
    bold: 'Helvetica-Bold',
    italics: 'Helvetica-Oblique',
    bolditalics: 'Helvetica-BoldOblique',
  },
});

// The standard AFM font lacks the ₱ glyph, so amounts use the "PHP" code
// (mirrors statements/soa-pdf.ts).
function money(amount: string): string {
  const neg = amount.startsWith('-');
  const [intPart, dec] = (neg ? amount.slice(1) : amount).split('.');
  const grouped = intPart.replace(/\B(?=(\d{3})+(?!\d))/g, ',');
  return `${neg ? '-' : ''}PHP ${grouped}.${dec ?? '00'}`;
}

const BUCKET_LABELS: Array<[keyof BucketTotals, string]> = [
  ['b1_30', '1–30'],
  ['b31_60', '31–60'],
  ['b61_90', '61–90'],
  ['b90', '90+'],
];

/** A 5-column bucket row: four buckets + total, all right-aligned. */
function bucketRow(b: BucketTotals, total: string, opts: { bold?: boolean } = {}): Content[] {
  return [
    ...BUCKET_LABELS.map(([key]): Content => ({ text: money(b[key]), alignment: 'right', bold: opts.bold })),
    { text: money(total), alignment: 'right', bold: true },
  ];
}

function bucketHeader(): Content[] {
  return [
    ...BUCKET_LABELS.map(([, label]): Content => ({ text: label, style: 'th', alignment: 'right' })),
    { text: 'Total', style: 'th', alignment: 'right' },
  ];
}

function tenantBlock(t: ArrearsTenant): Content[] {
  const name = t.tenantName ?? 'Unclaimed tenancy';
  const heading = t.movedOut ? `${name}  (moved out)` : name;
  const billRows: Content[][] = [
    [
      { text: 'Type', style: 'th' },
      { text: 'Due', style: 'th' },
      { text: 'Days past due', style: 'th', alignment: 'right' },
      { text: 'Bucket', style: 'th' },
      { text: 'Remaining', style: 'th', alignment: 'right' },
    ],
    ...t.bills.map((bill): Content[] => [
      { text: bill.type },
      { text: bill.dueDate.slice(0, 10) },
      { text: String(bill.daysPastDue), alignment: 'right' },
      { text: BUCKET_LABELS.find(([k]) => k === bill.bucket)?.[1] ?? bill.bucket, alignment: 'left' },
      { text: money(bill.remaining), alignment: 'right' },
    ]),
  ];
  return [
    { text: heading, bold: true, margin: [12, 8, 0, 2] },
    {
      margin: [12, 0, 0, 6],
      table: { headerRows: 1, widths: ['*', 70, 70, 50, 78], body: billRows },
      layout: 'lightHorizontalLines',
    },
  ];
}

function houseBlock(h: ArrearsHouse): Content[] {
  return [
    { text: h.houseName, style: 'h2', margin: [0, 12, 0, 4] },
    {
      table: {
        headerRows: 1,
        widths: [60, 60, 60, 60, 78],
        body: [bucketHeader(), bucketRow(h.totals.byBucket, h.totals.total, { bold: true })],
      },
      layout: 'lightHorizontalLines',
    },
    ...h.tenants.flatMap(tenantBlock),
  ];
}

function buildDoc(report: ArrearsReport, generatedAt: string): TDocumentDefinitions {
  const content: Content[] = [
    { text: 'Arrears aging', style: 'h1' },
    { text: `Overdue balances as of ${generatedAt} (Asia/Manila)`, color: '#666666', margin: [0, 0, 0, 12] },
  ];

  if (report.houses.length === 0) {
    content.push({ text: 'No arrears — everyone’s paid up.', italics: true, color: '#666666' });
  } else {
    content.push(
      { text: 'OWNER-WIDE TOTAL', style: 'label' },
      {
        margin: [0, 2, 0, 4],
        table: {
          headerRows: 1,
          widths: [60, 60, 60, 60, 78],
          body: [bucketHeader(), bucketRow(report.totals.byBucket, report.totals.total, { bold: true })],
        },
        layout: 'lightHorizontalLines',
      },
      ...report.houses.flatMap(houseBlock),
    );
  }

  return {
    defaultStyle: { font: 'Helvetica', fontSize: 9 },
    pageMargins: [40, 56, 40, 48],
    header: {
      text: 'StayNa — Arrears Aging',
      margin: [40, 22, 40, 0],
      fontSize: 8,
      color: '#888888',
    },
    footer: (page: number, count: number): Content => ({
      text: `Generated ${generatedAt} · Page ${page} of ${count}`,
      alignment: 'center',
      fontSize: 7,
      color: '#888888',
      margin: [0, 18, 0, 0],
    }),
    content,
    styles: {
      h1: { fontSize: 16, bold: true },
      h2: { fontSize: 12, bold: true },
      th: { bold: true, fontSize: 9, fillColor: '#f2f2f2' },
      label: { fontSize: 7, bold: true, color: '#999999' },
    },
  };
}

/** Render the arrears report to a PDF buffer. */
export function renderArrearsPdf(report: ArrearsReport, generatedAt: string): Promise<Buffer> {
  const pdf = printer.createPdfKitDocument(buildDoc(report, generatedAt));
  return new Promise<Buffer>((resolve, reject) => {
    const chunks: Buffer[] = [];
    pdf.on('data', (chunk: Buffer) => chunks.push(chunk));
    pdf.on('end', () => resolve(Buffer.concat(chunks)));
    pdf.on('error', reject);
    pdf.end();
  });
}
