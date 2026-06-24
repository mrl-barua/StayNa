# Arrears Export (PDF/CSV) — Implementation Plan (Phase 3.2, increment 2)

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Let a PRO owner export the existing Arrears Aging report as a PDF or CSV from the `ArrearsAgingScreen`, generated server-side and delivered via the device share sheet.

**Architecture:** Two new endpoints on the existing `ReportsController` (`GET /reports/arrears.pdf`, `GET /reports/arrears.csv`) call the existing `ReportsService.arrears(ownerId)` (no new report logic, no schema change) and hand the result to two pure renderers — `renderArrearsCsv` (csv-stringify) and `renderArrearsPdf` (pdfmake, mirroring `statements/soa-pdf.ts`) — returned as a `StreamableFile`. On Flutter, `ReportsRepository` gains byte-download methods, a small `file_share` helper writes the bytes to a temp file and opens the OS share sheet, and the arrears screen's app bar gets an export action with a PDF/CSV picker.

**Tech Stack:** NestJS, pdfmake (already a dep), **csv-stringify (new)**; Flutter, Dio, Riverpod, **share_plus + path_provider (new)**.

## Global Constraints

- **Spec:** `PHASE3.md` §3 ("Reporting depth — Arrears Export"). Both renderers consume the exact `ArrearsReport` from `arrears()` — **no new report data, no schema change, no migration**.
- **PRO gate / scope:** reuse `ReportsService.arrears(ownerId)`'s existing `owner.tier === Tier.PRO` check (throws `ForbiddenException`) — do NOT add a second gate. Owner-only (`@Roles(Role.OWNER)`), owner from `@CurrentUser()`, owner-scoped (no IDOR — the report already is).
- **Money:** the report's money fields are already `.toFixed(2)` decimal strings. CSV emits them **plain** (no ₱, no thousands separators). PDF formats as `PHP 1,234.00` (mirror `soa-pdf.ts`'s `money()` — the standard AFM font lacks the ₱ glyph). Never parse money to float on the backend.
- **Dates:** Asia/Manila. Filename + PDF generated-date derive from `manilaToday()` (`backend/src/bills/manila-date.ts`), which returns a UTC-midnight `Date`; `manilaToday().toISOString().slice(0, 10)` is the Manila calendar date `YYYY-MM-DD`. CSV `DueDate` = `bill.dueDate.slice(0, 10)` (the report's `dueDate` is an ISO string).
- **CSV columns (exact order):** `House, Tenant, MovedOut, BillType, DueDate, DaysPastDue, Bucket, Remaining`. One row per overdue bill. `MovedOut` = `true`/`false`; null tenant name → empty string; `Bucket` = the key (`b1_30`/`b31_60`/`b61_90`/`b90`). No subtotal rows. Empty report → header row only.
- **Backend coverage floor:** statements 41 / branches 40 / functions 46 / lines 42 — must not regress. Run backend commands from `backend/`.
- **Flutter:** package import prefix is `package:boarding_house/...`. Run Flutter commands from `app/`. Every Flutter implementer runs `flutter analyze` over the **whole app**; the known-clean baseline is exactly **2** pre-existing `info` deprecations in `test/pill_nav_bar_test.dart` — anything else is new and must be fixed. Riverpod/codegen unchanged (no new providers needed). Flutter tests are data-layer only (`FakeAdapter`); screens and plugin-backed helpers are not widget-tested.
- **Commits** end with the two trailers:
  `Co-Authored-By: Claude Opus 4.8 (1M context) <noreply@anthropic.com>`
  `Claude-Session: https://claude.ai/code/session_01D41nBCAMEUajwwZs6dpG8x`

---

## File Structure

- Create `backend/src/reports/reports-csv.ts` — `renderArrearsCsv(report)` (pure).
- Create `backend/src/reports/reports-csv.spec.ts`.
- Create `backend/src/reports/reports-pdf.ts` — `renderArrearsPdf(report, generatedAt)` (pure, pdfmake).
- Create `backend/src/reports/reports-pdf.spec.ts`.
- Modify `backend/src/reports/reports.controller.ts` — add the `.pdf` / `.csv` endpoints.
- Modify `backend/package.json` — add `csv-stringify`.
- Modify `app/lib/features/reports/data/reports_repository.dart` — add `arrearsPdf()` / `arrearsCsv()`.
- Modify `app/test/features/reports/reports_repository_test.dart` — cover the two byte downloads.
- Create `app/lib/core/utils/file_share.dart` — `shareBytes(...)` helper.
- Modify `app/lib/features/reports/presentation/arrears_aging_screen.dart` — app-bar export action + format picker.
- Modify `app/pubspec.yaml` — add `share_plus`, `path_provider`.

---

### Task 1: Backend — CSV renderer

**Files:**
- Create: `backend/src/reports/reports-csv.ts`
- Create: `backend/src/reports/reports-csv.spec.ts`
- Modify: `backend/package.json` (add `csv-stringify`)

**Interfaces:**
- Consumes: `ArrearsReport` from `./dto/arrears.dto`.
- Produces: `renderArrearsCsv(report: ArrearsReport): string`.

- [ ] **Step 1: Add the dependency**

Run: `cd backend && npm install csv-stringify`
(csv-stringify ships its own TypeScript types — no `@types/*` needed. Confirm it appears under `dependencies` in `backend/package.json`.)

- [ ] **Step 2: Write the failing spec**

Create `backend/src/reports/reports-csv.spec.ts`:

```ts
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
```

- [ ] **Step 3: Run it — expect failure**

Run: `cd backend && npx jest reports-csv`
Expected: FAIL — `Cannot find module './reports-csv'`.

- [ ] **Step 4: Implement the renderer**

Create `backend/src/reports/reports-csv.ts`:

```ts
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
```

- [ ] **Step 5: Run it — expect PASS**

Run: `cd backend && npx jest reports-csv`
Expected: PASS (all 5 cases).

- [ ] **Step 6: Commit**

```bash
git add backend/src/reports/reports-csv.ts backend/src/reports/reports-csv.spec.ts backend/package.json backend/package-lock.json
git commit -m "feat(api): arrears CSV renderer"
```
(End with the two trailers.)

---

### Task 2: Backend — PDF renderer

**Files:**
- Create: `backend/src/reports/reports-pdf.ts`
- Create: `backend/src/reports/reports-pdf.spec.ts`

**Interfaces:**
- Consumes: `ArrearsReport`, `BucketTotals` from `./dto/arrears.dto`.
- Produces: `renderArrearsPdf(report: ArrearsReport, generatedAt: string): Promise<Buffer>`.

**Grounding note (do first):** open `backend/src/statements/soa-pdf.ts` — copy its `PdfPrinter` constructor boilerplate (the `PdfKitDoc`/`PdfPrinterCtor` cast, the `Helvetica` font map, and the buffer-collecting `render` promise) and its `money()` helper verbatim. This task mirrors that file's structure for a different document body.

- [ ] **Step 1: Write the failing spec**

Create `backend/src/reports/reports-pdf.spec.ts`:

```ts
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
```

- [ ] **Step 2: Run it — expect failure**

Run: `cd backend && npx jest reports-pdf`
Expected: FAIL — `Cannot find module './reports-pdf'`.

- [ ] **Step 3: Implement the renderer**

Create `backend/src/reports/reports-pdf.ts`. Reuse the boilerplate from `soa-pdf.ts` (constructor cast, font map, `money()`, and the buffer promise) and build an arrears document:

```ts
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
      { text: bill.bucket === 'b90' ? '90+' : bill.bucket, alignment: 'left' },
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
```

- [ ] **Step 4: Run it — expect PASS**

Run: `cd backend && npx jest reports-pdf`
Expected: PASS (both cases).

- [ ] **Step 5: Commit**

```bash
git add backend/src/reports/reports-pdf.ts backend/src/reports/reports-pdf.spec.ts
git commit -m "feat(api): arrears PDF renderer"
```
(Two trailers.)

---

### Task 3: Backend — export endpoints on ReportsController

**Files:**
- Modify: `backend/src/reports/reports.controller.ts`

**Interfaces:**
- Consumes: `renderArrearsCsv` (Task 1), `renderArrearsPdf` (Task 2), `ReportsService.arrears`, `manilaToday`.
- Produces: `GET /reports/arrears.pdf` and `GET /reports/arrears.csv` (both `Role.OWNER`, PRO-gated via `arrears()`), returning `StreamableFile`.

**Grounding note (do first):** open `backend/src/statements/statements.controller.ts` — the `soaPdf` handler is the exact `StreamableFile` + `disposition` shape to mirror.

- [ ] **Step 1: Add the endpoints**

Replace the body of `backend/src/reports/reports.controller.ts` with (keeps the existing `arrears` JSON endpoint, adds two siblings):

```ts
import { Controller, Get, StreamableFile } from '@nestjs/common';
import { ApiBearerAuth, ApiOperation, ApiTags } from '@nestjs/swagger';
import { Role } from '@prisma/client';
import { manilaToday } from '../bills/manila-date';
import { CurrentUser } from '../common/decorators/current-user.decorator';
import type { AuthUser } from '../common/decorators/current-user.decorator';
import { Roles } from '../common/decorators/roles.decorator';
import { renderArrearsCsv } from './reports-csv';
import { renderArrearsPdf } from './reports-pdf';
import { ReportsService } from './reports.service';

@ApiTags('reports')
@ApiBearerAuth()
@Roles(Role.OWNER)
@Controller('reports')
export class ReportsController {
  constructor(private readonly reports: ReportsService) {}

  @Get('arrears')
  @ApiOperation({ summary: "A Pro owner's arrears aging (collections worklist)" })
  arrears(@CurrentUser() u: AuthUser) {
    return this.reports.arrears(u.id);
  }

  @Get('arrears.pdf')
  @ApiOperation({ summary: "A Pro owner's arrears aging as a PDF" })
  async arrearsPdf(@CurrentUser() u: AuthUser): Promise<StreamableFile> {
    const report = await this.reports.arrears(u.id);
    const date = manilaToday().toISOString().slice(0, 10);
    const buffer = await renderArrearsPdf(report, date);
    return new StreamableFile(buffer, {
      type: 'application/pdf',
      disposition: `attachment; filename="arrears-aging-${date}.pdf"`,
    });
  }

  @Get('arrears.csv')
  @ApiOperation({ summary: "A Pro owner's arrears aging as a CSV" })
  async arrearsCsv(@CurrentUser() u: AuthUser): Promise<StreamableFile> {
    const report = await this.reports.arrears(u.id);
    const date = manilaToday().toISOString().slice(0, 10);
    const buffer = Buffer.from(renderArrearsCsv(report), 'utf8');
    return new StreamableFile(buffer, {
      type: 'text/csv',
      disposition: `attachment; filename="arrears-aging-${date}.csv"`,
    });
  }
}
```

> Route note: NestJS treats `arrears.pdf` / `arrears.csv` as literal path segments (the `.` is not special), so these three GETs coexist cleanly under `/reports`. No module change is needed — `ReportsModule` already provides `ReportsService`.

- [ ] **Step 2: Build + full test + coverage**

Run: `cd backend && npm run build && npm test`
Expected: build clean; all suites green (incl. the new `reports-csv` / `reports-pdf` specs and the e2e app-boot test that instantiates `ReportsModule`); coverage ≥ floor 41/40/46/42.

- [ ] **Step 3: Commit**

```bash
git add backend/src/reports/reports.controller.ts
git commit -m "feat(api): arrears export endpoints — GET /reports/arrears.pdf|.csv"
```
(Two trailers.)

---

### Task 4: Flutter — repository byte-download methods

**Files:**
- Modify: `app/lib/features/reports/data/reports_repository.dart`
- Modify: `app/test/features/reports/reports_repository_test.dart`

**Interfaces:**
- Consumes: `dioProvider` (existing), the existing `reportsRepositoryProvider`.
- Produces: `ReportsRepository.arrearsPdf(): Future<List<int>>` and `arrearsCsv(): Future<List<int>>`.

- [ ] **Step 1: Add the failing test cases**

Add these two tests inside the existing `main()` in `app/test/features/reports/reports_repository_test.dart` (after the existing test; add `import 'dart:convert';` at the top of the file):

```dart
  test('GET /reports/arrears.pdf downloads bytes', () async {
    adapter.on('GET', '/reports/arrears.pdf', body: '%PDF-1.7 fake-pdf-bytes');
    final bytes = await repo.arrearsPdf();
    expect(adapter.lastRequest.path, '/reports/arrears.pdf');
    expect(bytes, isNotEmpty);
    expect(utf8.decode(bytes), startsWith('%PDF-'));
  });

  test('GET /reports/arrears.csv downloads bytes', () async {
    adapter.on('GET', '/reports/arrears.csv', body: 'House,Tenant\nSunrise,Tina\n');
    final bytes = await repo.arrearsCsv();
    expect(adapter.lastRequest.path, '/reports/arrears.csv');
    expect(utf8.decode(bytes), startsWith('House,Tenant'));
  });
```

- [ ] **Step 2: Run it — expect failure**

Run: `cd app && flutter test test/features/reports/reports_repository_test.dart`
Expected: FAIL — `arrearsPdf`/`arrearsCsv` not defined.

- [ ] **Step 3: Implement the methods**

In `app/lib/features/reports/data/reports_repository.dart`, add to the `ReportsRepository` class (after `arrears()`):

```dart
  Future<List<int>> arrearsPdf() => _download('/reports/arrears.pdf');

  Future<List<int>> arrearsCsv() => _download('/reports/arrears.csv');

  Future<List<int>> _download(String path) async {
    final res = await _dio.get<List<int>>(
      path,
      options: Options(responseType: ResponseType.bytes),
    );
    return res.data ?? const <int>[];
  }
```

- [ ] **Step 4: Run it — expect PASS**

Run: `cd app && flutter test test/features/reports/reports_repository_test.dart`
Expected: PASS (all three tests in the file).

- [ ] **Step 5: Analyze (whole app) + commit**

Run: `cd app && flutter analyze` → clean except the 2 known deprecations.
```bash
git add app/lib/features/reports/data/reports_repository.dart app/test/features/reports/reports_repository_test.dart
git commit -m "feat(app): arrears export repository byte downloads"
```
(Two trailers.)

---

### Task 5: Flutter — share helper + screen export action

**Files:**
- Create: `app/lib/core/utils/file_share.dart`
- Modify: `app/lib/features/reports/presentation/arrears_aging_screen.dart`
- Modify: `app/pubspec.yaml` (add `share_plus`, `path_provider`)

**Interfaces:**
- Consumes: `ReportsRepository.arrearsPdf()/arrearsCsv()` + `reportsRepositoryProvider` (Task 4), `ArrearsReport.isEmpty` (existing).
- Produces: `shareBytes({required List<int> bytes, required String filename, required String mimeType})`; the export UI on `ArrearsAgingScreen`.

- [ ] **Step 1: Add the dependencies**

Run: `cd app && flutter pub add share_plus path_provider`
Expected: both added under `dependencies` in `app/pubspec.yaml`; `flutter pub get` runs.

- [ ] **Step 2: Implement the share helper**

Create `app/lib/core/utils/file_share.dart`:

```dart
import 'dart:io';

import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

/// Writes [bytes] to a temp file named [filename] and opens the OS share sheet.
Future<void> shareBytes({
  required List<int> bytes,
  required String filename,
  required String mimeType,
}) async {
  final dir = await getTemporaryDirectory();
  final file = File('${dir.path}/$filename');
  await file.writeAsBytes(bytes, flush: true);
  await Share.shareXFiles([XFile(file.path, mimeType: mimeType)]);
}
```

- [ ] **Step 3: Wire the export action into the screen**

In `app/lib/features/reports/presentation/arrears_aging_screen.dart`:

(a) Add imports near the existing ones:
```dart
import '../../../core/utils/file_share.dart';
import '../data/reports_repository.dart';
```

(b) Replace the `Scaffold(appBar: AppBar(title: const Text('Arrears aging')),` line so the app bar carries an export action gated on a loaded, non-empty report. Change the top of `build`'s return to:

```dart
    final report = ref.watch(arrearsReportProvider);
    final canExport = report.valueOrNull?.isEmpty == false;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Arrears aging'),
        actions: [
          IconButton(
            icon: const Icon(Icons.ios_share),
            tooltip: 'Export',
            onPressed: canExport ? () => _showExportSheet(context, ref) : null,
          ),
        ],
      ),
```
(Leave the rest of the `report.when(...)` body unchanged.)

(c) Add these two methods to the `ArrearsAgingScreen` class (after `build`):

```dart
  void _showExportSheet(BuildContext context, WidgetRef ref) {
    showModalBottomSheet<void>(
      context: context,
      builder: (sheetContext) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.picture_as_pdf_outlined),
              title: const Text('Export as PDF'),
              onTap: () {
                Navigator.pop(sheetContext);
                _export(context, ref, _ExportFormat.pdf);
              },
            ),
            ListTile(
              leading: const Icon(Icons.table_chart_outlined),
              title: const Text('Export as CSV'),
              onTap: () {
                Navigator.pop(sheetContext);
                _export(context, ref, _ExportFormat.csv);
              },
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _export(BuildContext context, WidgetRef ref, _ExportFormat fmt) async {
    final messenger = ScaffoldMessenger.of(context);
    final repo = ref.read(reportsRepositoryProvider);
    messenger.showSnackBar(const SnackBar(content: Text('Preparing export…')));
    try {
      final bytes = fmt == _ExportFormat.pdf ? await repo.arrearsPdf() : await repo.arrearsCsv();
      await shareBytes(
        bytes: bytes,
        filename: 'arrears-aging.${fmt == _ExportFormat.pdf ? 'pdf' : 'csv'}',
        mimeType: fmt == _ExportFormat.pdf ? 'application/pdf' : 'text/csv',
      );
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text('Export failed: $e')));
    }
  }
```

(d) Add this enum at the bottom of the file (top-level):

```dart
enum _ExportFormat { pdf, csv }
```

- [ ] **Step 4: Analyze (whole app)**

Run: `cd app && flutter analyze`
Expected: "No issues found!" except the 2 known `pill_nav_bar_test.dart` deprecations. (Fix any new issue — e.g. an unawaited future or unused import.)

- [ ] **Step 5: Full test suite**

Run: `cd app && flutter test`
Expected: all green (the new repo tests included; no widget test for the screen/helper, per convention).

- [ ] **Step 6: Commit**

```bash
git add app/lib/core/utils/file_share.dart app/lib/features/reports/presentation/arrears_aging_screen.dart app/pubspec.yaml app/pubspec.lock
git commit -m "feat(app): arrears export action + share sheet"
```
(Two trailers.)

- [ ] **Step 7: Manual device smoke** (deferred to a human — per `CLAUDE.md`, never an emulator)

```bash
adb devices && adb reverse tcp:3001 tcp:3001
cd app && flutter run --dart-define=API_BASE_URL=http://127.0.0.1:3001
```
As a PRO owner with overdue bills: dashboard → overdue row → **Arrears aging** → tap the **export** icon → pick **PDF**, confirm the share sheet opens with a valid PDF; repeat for **CSV**. Confirm the export icon is **disabled** on the empty ("No arrears") state.

---

## Self-Review (against PHASE3.md §3)

- **Export arrears only; both PDF + CSV; backend-generated** → Tasks 1–3 (renderers + endpoints reusing `arrears()`). ✓
- **PRO-gated, owner-scoped, reuse existing gate** → endpoints call `arrears()` which throws for non-PRO; `@Roles(Role.OWNER)` + `@CurrentUser()`; no second gate. ✓
- **CSV flat, one row/bill, exact columns, YYYY-MM-DD, true/false, plain money, null→empty, empty→header-only** → Task 1 + its 5 specs. ✓
- **PDF: title + generated date, owner-wide totals, house→tenant (moved-out marker)→bills table; empty → "No arrears"** → Task 2 + 2 specs. ✓
- **Filename `arrears-aging-YYYY-MM-DD.(pdf|csv)`, Manila date** → Task 3 via `manilaToday().toISOString().slice(0,10)`. ✓
- **Flutter: byte download repo + FakeAdapter tests** → Task 4. ✓
- **System share sheet (share_plus + path_provider); export icon in app bar; format picker; disabled when empty** → Task 5. ✓
- **New deps:** backend `csv-stringify` (Task 1); Flutter `share_plus` + `path_provider` (Task 5). ✓
- **No schema change / no new report data / coverage floor / whole-app analyze baseline** → honored across tasks. ✓

**Type consistency:** `renderArrearsCsv(report): string` and `renderArrearsPdf(report, generatedAt): Promise<Buffer>` are produced in Tasks 1/2 and consumed verbatim in Task 3. `arrearsPdf()/arrearsCsv(): Future<List<int>>` produced in Task 4, consumed in Task 5. `shareBytes({bytes, filename, mimeType})` produced + consumed in Task 5. All consume the existing `ArrearsReport`/`ArrearsReport.isEmpty` shapes unchanged.

**Known grounding items for implementers (flagged inline):**
1. `csv-stringify/sync` `stringify(records, { header, columns })` behavior with array records — Task 1.
2. pdfmake boilerplate + `money()` copied from `soa-pdf.ts` — Task 2.
3. `StreamableFile`/`disposition` shape from `statements.controller.ts` — Task 3.
4. Dio `ResponseType.bytes` returning `List<int>` through `FakeAdapter` — Task 4.
