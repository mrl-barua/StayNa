# Arrears Aging Report — Implementation Plan (Phase 3.2, increment 1)

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Build the owner-only, PRO-gated **Arrears Aging** collections report specced in [`PHASE3.md`](../../../PHASE3.md) §2 — a `GET /reports/arrears` endpoint that returns overdue debt as house → tenant → bills bucketed by days past due, and a Flutter drill-down screen reached from the dashboard's overdue row.

**Architecture:** A new backend `reports/` NestJS module with a `ReportsService.arrears(ownerId)` that reuses the dashboard's exact money primitives (`withDerivedStatus`, `manilaToday`, `Prisma.Decimal`) to compute per-bill remaining + overdue status, then buckets and groups them. A new Flutter `features/reports/` feature (model + repo + `@riverpod` provider + `ArrearsAgingScreen`) mirroring `features/bills`. The dashboard's existing overdue attention row is repointed to the new report; per-bill rows deep-link to the existing owner bill detail.

**Tech Stack:** NestJS, Prisma + PostgreSQL (no schema change), class — Jest service specs; Flutter, Riverpod (codegen), Dio, go_router, hand-rolled `FakeAdapter` tests. No new dependencies.

## Global Constraints

- Money is `Decimal` end-to-end on the backend — never float. Use `new Prisma.Decimal(...)`, `.plus/.minus/.gt`, `.toFixed(2)` only at the response edge. Mirror `backend/src/dashboard/dashboard.service.ts` (`ZERO`, `sum()`). (DESIGN.md / PHASE3.md §2)
- Dates in **Asia/Manila**: use `manilaToday()` from `backend/src/bills/manila-date.ts` for "today". `daysPastDue = floor((today − dueDate)/86400000)`.
- **Inclusion rule (verbatim from spec):** a bill counts when `remaining > 0` AND not voided (`voidedAt: null`) AND past due. Compute remaining + overdue via `withDerivedStatus(bill, today)` from `backend/src/bills/bill-status.ts`: `remaining = bill.amount.minus(derived.approvedTotal)`; include only when `derived.status === 'OVERDUE'` and `remaining.gt(0)`. Not-yet-due and voided bills never contribute.
- **Buckets:** `b1_30` (1–30) / `b31_60` (31–60) / `b61_90` (61–90) / `b90` (≥91, "90+"). One tenant's bills can span buckets.
- **Scope:** all bills under the owner's houses (`tenancy.room.house.ownerId`) with **NO tenancy-status filter** — moved-out (archived) tenants who still owe MUST appear, flagged `movedOut: tenancy.status === 'ARCHIVED'`.
- **PRO gate:** mirror `dashboard.service.ts` — `owner.tier !== Tier.PRO` → `ForbiddenException`. Owner-only (`@Roles(Role.OWNER)`).
- **No IDOR:** every query scoped by `house.ownerId`. **No schema change / migration.**
- Backend coverage floor (statements 41 / branches 40 / functions 46 / lines 42) must NOT regress — the service method gets full specs. Run backend commands from `backend/`.
- Flutter: package import prefix is `package:boarding_house/...`. Every Flutter implementer runs `flutter analyze` over the **whole app** (not a scoped path); 2 pre-existing `test/pill_nav_bar_test.dart` deprecations are the known baseline. Money via `formatPeso`; status/emphasis via `context.colors` (color **+ label**, never color alone). Run Flutter commands from `app/`. Riverpod uses codegen (`@riverpod` + `part`, `dart run build_runner build --delete-conflicting-outputs`); generated `.g.dart` files are committed.

---

## File Structure

- Create `backend/src/reports/reports.service.ts` (+ `.spec.ts`) — the arrears aging logic + PRO gate.
- Create `backend/src/reports/reports.controller.ts` — `GET /reports/arrears`.
- Create `backend/src/reports/reports.module.ts` — module wiring.
- Create `backend/src/reports/dto/arrears.dto.ts` — response types (interfaces / Swagger DTOs).
- Modify `backend/src/app.module.ts` — register `ReportsModule`.
- Create `app/lib/features/reports/domain/models.dart` — `ArrearsReport`, `ArrearsHouse`, `ArrearsTenant`, `ArrearsBill`, `BucketTotals`.
- Create `app/lib/features/reports/data/reports_repository.dart` — `ReportsRepository` + provider.
- Create `app/lib/features/reports/application/reports_providers.dart` (+ `.g.dart`) — `arrearsReportProvider`.
- Create `app/lib/features/reports/presentation/arrears_aging_screen.dart` — the drill-down screen.
- Modify `app/lib/features/dashboard/presentation/widgets/attention_list.dart` — repoint the overdue row to `/o/dashboard/arrears`.
- Modify `app/lib/core/router/app_router.dart` — register `/o/dashboard/arrears`.

---

### Task 1: Backend — `reports/` module, arrears service + endpoint

**Files:**
- Create: `backend/src/reports/reports.service.ts`
- Create: `backend/src/reports/reports.service.spec.ts`
- Create: `backend/src/reports/reports.controller.ts`
- Create: `backend/src/reports/reports.module.ts`
- Create: `backend/src/reports/dto/arrears.dto.ts`
- Modify: `backend/src/app.module.ts`

**Interfaces:**
- Produces: `ReportsService.arrears(ownerId: string): Promise<ArrearsReport>` and `GET /reports/arrears` (Role.OWNER). `ArrearsReport` shape (all money strings, `toFixed(2)`):
  ```ts
  type BucketKey = 'b1_30' | 'b31_60' | 'b61_90' | 'b90';
  interface BucketTotals { b1_30: string; b31_60: string; b61_90: string; b90: string; }
  interface ArrearsBill { billId: string; type: string; dueDate: string; daysPastDue: number; bucket: BucketKey; remaining: string; }
  interface ArrearsTenant { tenancyId: string; tenantName: string | null; movedOut: boolean; totals: { byBucket: BucketTotals; total: string }; bills: ArrearsBill[]; }
  interface ArrearsHouse { houseId: string; houseName: string; totals: { byBucket: BucketTotals; total: string }; tenants: ArrearsTenant[]; }
  interface ArrearsReport { totals: { byBucket: BucketTotals; total: string }; houses: ArrearsHouse[]; }
  ```
- Consumes: `withDerivedStatus` (`../bills/bill-status`), `manilaToday` (`../bills/manila-date`), `PrismaService`, `Tier`/`Role`/`TenancyStatus` from `@prisma/client`.

**Grounding note (do first):** open `backend/src/dashboard/dashboard.service.ts` and `backend/src/bills/bill-status.ts`. Confirm `withDerivedStatus(bill, today)` returns `{ approvedTotal: Prisma.Decimal, status: string }` where `status === 'OVERDUE'` for past-due bills with remaining, and what `bill` fields it needs (`amount`, `dueDate`, `payments: { amount, status }`). Mirror the dashboard's select + Decimal style exactly. Confirm `manilaToday()` returns a `Date`. Confirm a tenancy's tenant name path (`tenancy.user.name`, nullable) and `TenancyStatus.ARCHIVED`.

- [ ] **Step 1: Write the failing service spec**

Create `backend/src/reports/reports.service.spec.ts`. Mirror the prisma-mock style used in `backend/src/dashboard/dashboard.service.spec.ts` (ground it for the exact mock shape — a hand-provided `PrismaService` with `user.findUniqueOrThrow` and `bill.findMany`). Build bills as plain objects with `Prisma.Decimal` amounts and `payments` arrays so the real `withDerivedStatus` runs.

```ts
import { ForbiddenException } from '@nestjs/common';
import { Prisma, Tier } from '@prisma/client';
import { ReportsService } from './reports.service';

// today is fixed by manilaToday(); tests compute dueDate relative to "now" so
// they stay valid regardless of the run date. Use a helper that subtracts days
// from the service's notion of today by constructing dueDate = today - N days.
// Simplest robust approach: drive dueDate off the real manilaToday().
import { manilaToday } from '../bills/manila-date';

function daysAgo(n: number): Date {
  const t = manilaToday();
  return new Date(t.getTime() - n * 86_400_000);
}

const D = (s: string | number) => new Prisma.Decimal(s);

function makeService(bills: any[], tier: Tier = Tier.PRO) {
  const prisma = {
    user: { findUniqueOrThrow: jest.fn().mockResolvedValue({ tier }) },
    bill: { findMany: jest.fn().mockResolvedValue(bills) },
  };
  return { service: new ReportsService(prisma as any), prisma };
}

function bill(over: Partial<any> = {}) {
  return {
    id: 'b1', type: 'RENT', amount: D('500'), dueDate: daysAgo(45),
    voidedAt: null,
    payments: [], // no accepted payments → remaining = amount
    tenancy: {
      id: 't1', status: 'ACTIVE', user: { name: 'Tina Tenant' },
      room: { house: { id: 'h1', name: 'Sunrise House' } },
    },
    ...over,
  };
}

describe('ReportsService.arrears', () => {
  it('403s a non-PRO owner', async () => {
    const { service } = makeService([], Tier.FREE);
    await expect(service.arrears('o1')).rejects.toBeInstanceOf(ForbiddenException);
  });

  it('buckets a 45-day-overdue bill into b31_60 with its remaining', async () => {
    const { service } = makeService([bill({ dueDate: daysAgo(45) })]);
    const r = await service.arrears('o1');
    expect(r.houses).toHaveLength(1);
    const h = r.houses[0];
    expect(h.houseName).toBe('Sunrise House');
    const t = h.tenants[0];
    expect(t.tenantName).toBe('Tina Tenant');
    expect(t.movedOut).toBe(false);
    expect(t.bills[0].bucket).toBe('b31_60');
    expect(t.bills[0].daysPastDue).toBe(45);
    expect(t.bills[0].remaining).toBe('500.00');
    expect(t.totals.byBucket.b31_60).toBe('500.00');
    expect(h.totals.total).toBe('500.00');
    expect(r.totals.total).toBe('500.00');
  });

  it('honors bucket boundaries (30→b1_30, 31→b31_60, 90→b61_90, 91→b90)', async () => {
    const { service } = makeService([
      bill({ id: 'a', dueDate: daysAgo(30) }),
      bill({ id: 'b', dueDate: daysAgo(31) }),
      bill({ id: 'c', dueDate: daysAgo(90) }),
      bill({ id: 'd', dueDate: daysAgo(91) }),
    ]);
    const r = await service.arrears('o1');
    const byId = Object.fromEntries(r.houses[0].tenants[0].bills.map((b) => [b.billId, b.bucket]));
    expect(byId).toEqual({ a: 'b1_30', b: 'b31_60', c: 'b61_90', d: 'b90' });
  });

  it('excludes not-yet-due and voided bills, and fully-paid (remaining 0)', async () => {
    const { service } = makeService([
      bill({ id: 'future', dueDate: daysAgo(-5) }),                 // due in 5 days
      bill({ id: 'paid', dueDate: daysAgo(40),                       // accepted payment covers it
             payments: [{ amount: D('500'), status: 'ACCEPTED' }] }),
    ]);
    const r = await service.arrears('o1');
    expect(r.houses).toHaveLength(0);
    expect(r.totals.total).toBe('0.00');
  });

  it('subtracts accepted partial payments from remaining', async () => {
    const { service } = makeService([
      bill({ amount: D('500'), payments: [{ amount: D('200'), status: 'ACCEPTED' }] }),
    ]);
    const r = await service.arrears('o1');
    expect(r.houses[0].tenants[0].bills[0].remaining).toBe('300.00');
  });

  it('includes moved-out (archived) tenants who still owe, flagged movedOut', async () => {
    const { service } = makeService([
      bill({ tenancy: { id: 't9', status: 'ARCHIVED', user: { name: 'Gone Guy' },
        room: { house: { id: 'h1', name: 'Sunrise House' } } } }),
    ]);
    const r = await service.arrears('o1');
    expect(r.houses[0].tenants[0].movedOut).toBe(true);
    expect(r.houses[0].tenants[0].tenantName).toBe('Gone Guy');
  });

  it('spreads one tenant\'s bills across buckets and sums totals', async () => {
    const { service } = makeService([
      bill({ id: 'x', amount: D('500'), dueDate: daysAgo(45) }),  // b31_60
      bill({ id: 'y', amount: D('1500'), dueDate: daysAgo(100) }), // b90
    ]);
    const t = (await service.arrears('o1')).houses[0].tenants[0];
    expect(t.totals.byBucket.b31_60).toBe('500.00');
    expect(t.totals.byBucket.b90).toBe('1500.00');
    expect(t.totals.total).toBe('2000.00');
  });

  it('tolerates a null tenant name (unclaimed tenancy)', async () => {
    const { service } = makeService([
      bill({ tenancy: { id: 't0', status: 'ACTIVE', user: null,
        room: { house: { id: 'h1', name: 'Sunrise House' } } } }),
    ]);
    const r = await service.arrears('o1');
    expect(r.houses[0].tenants[0].tenantName).toBeNull();
  });

  it('scopes the bill query to the owner (no IDOR)', async () => {
    const { service, prisma } = makeService([]);
    await service.arrears('owner-42');
    const where = prisma.bill.findMany.mock.calls[0][0].where;
    expect(where).toMatchObject({ voidedAt: null, tenancy: { room: { house: { ownerId: 'owner-42' } } } });
    // No tenancy.status filter — archived debt must be included.
    expect(where.tenancy.status).toBeUndefined();
  });
});
```

- [ ] **Step 2: Run it — expect failure**

Run: `cd backend && npx jest reports.service`
Expected: FAIL — `Cannot find module './reports.service'`.

- [ ] **Step 3: Implement the DTO/types**

Create `backend/src/reports/dto/arrears.dto.ts`:

```ts
export type BucketKey = 'b1_30' | 'b31_60' | 'b61_90' | 'b90';

export interface BucketTotals {
  b1_30: string;
  b31_60: string;
  b61_90: string;
  b90: string;
}

export interface ArrearsBill {
  billId: string;
  type: string;
  dueDate: string;
  daysPastDue: number;
  bucket: BucketKey;
  remaining: string;
}

export interface ArrearsTenant {
  tenancyId: string;
  tenantName: string | null;
  movedOut: boolean;
  totals: { byBucket: BucketTotals; total: string };
  bills: ArrearsBill[];
}

export interface ArrearsHouse {
  houseId: string;
  houseName: string;
  totals: { byBucket: BucketTotals; total: string };
  tenants: ArrearsTenant[];
}

export interface ArrearsReport {
  totals: { byBucket: BucketTotals; total: string };
  houses: ArrearsHouse[];
}
```

- [ ] **Step 4: Implement the service**

Create `backend/src/reports/reports.service.ts`:

```ts
import { ForbiddenException, Injectable } from '@nestjs/common';
import { Prisma, TenancyStatus, Tier } from '@prisma/client';
import { withDerivedStatus } from '../bills/bill-status';
import { manilaToday } from '../bills/manila-date';
import { PrismaService } from '../prisma/prisma.service';
import {
  ArrearsBill,
  ArrearsReport,
  BucketKey,
  BucketTotals,
} from './dto/arrears.dto';

const ZERO = new Prisma.Decimal(0);

function bucketFor(daysPastDue: number): BucketKey {
  if (daysPastDue <= 30) return 'b1_30';
  if (daysPastDue <= 60) return 'b31_60';
  if (daysPastDue <= 90) return 'b61_90';
  return 'b90';
}

/** Mutable accumulator: Decimal per bucket + Decimal total. */
class Buckets {
  b1_30 = ZERO;
  b31_60 = ZERO;
  b61_90 = ZERO;
  b90 = ZERO;
  total = ZERO;
  add(bucket: BucketKey, amount: Prisma.Decimal) {
    this[bucket] = this[bucket].plus(amount);
    this.total = this.total.plus(amount);
  }
  toJson(): { byBucket: BucketTotals; total: string } {
    return {
      byBucket: {
        b1_30: this.b1_30.toFixed(2),
        b31_60: this.b31_60.toFixed(2),
        b61_90: this.b61_90.toFixed(2),
        b90: this.b90.toFixed(2),
      },
      total: this.total.toFixed(2),
    };
  }
}

interface TenantAcc {
  tenancyId: string;
  tenantName: string | null;
  movedOut: boolean;
  buckets: Buckets;
  bills: ArrearsBill[];
}
interface HouseAcc {
  houseId: string;
  houseName: string;
  buckets: Buckets;
  tenants: Map<string, TenantAcc>;
}

@Injectable()
export class ReportsService {
  constructor(private readonly prisma: PrismaService) {}

  /** Owner collections worklist: overdue debt by house → tenant → bills, aged. PRO-gated. */
  async arrears(ownerId: string): Promise<ArrearsReport> {
    const owner = await this.prisma.user.findUniqueOrThrow({
      where: { id: ownerId },
      select: { tier: true },
    });
    if (owner.tier !== Tier.PRO) {
      throw new ForbiddenException(
        'Reports are a Pro feature. Upgrade to Pro to see your arrears report.',
      );
    }

    const today = manilaToday();
    // No tenancy.status filter — moved-out debtors must appear.
    const bills = await this.prisma.bill.findMany({
      where: { voidedAt: null, tenancy: { room: { house: { ownerId } } } },
      select: {
        id: true,
        type: true,
        amount: true,
        dueDate: true,
        payments: { select: { amount: true, status: true } },
        tenancy: {
          select: {
            id: true,
            status: true,
            user: { select: { name: true } },
            room: { select: { house: { select: { id: true, name: true } } } },
          },
        },
      },
    });

    const houses = new Map<string, HouseAcc>();
    const grand = new Buckets();

    for (const bill of bills) {
      const derived = withDerivedStatus(bill, today);
      const remaining = bill.amount.minus(derived.approvedTotal);
      if (derived.status !== 'OVERDUE' || !remaining.gt(0)) continue;

      const daysPastDue = Math.floor(
        (today.getTime() - bill.dueDate.getTime()) / 86_400_000,
      );
      const bucket = bucketFor(daysPastDue);

      const h = bill.tenancy.room.house;
      let houseAcc = houses.get(h.id);
      if (!houseAcc) {
        houseAcc = {
          houseId: h.id,
          houseName: h.name,
          buckets: new Buckets(),
          tenants: new Map(),
        };
        houses.set(h.id, houseAcc);
      }
      const tn = bill.tenancy;
      let tenantAcc = houseAcc.tenants.get(tn.id);
      if (!tenantAcc) {
        tenantAcc = {
          tenancyId: tn.id,
          tenantName: tn.user?.name ?? null,
          movedOut: tn.status === TenancyStatus.ARCHIVED,
          buckets: new Buckets(),
          bills: [],
        };
        houseAcc.tenants.set(tn.id, tenantAcc);
      }

      tenantAcc.bills.push({
        billId: bill.id,
        type: bill.type,
        dueDate: bill.dueDate.toISOString(),
        daysPastDue,
        bucket,
        remaining: remaining.toFixed(2),
      });
      tenantAcc.buckets.add(bucket, remaining);
      houseAcc.buckets.add(bucket, remaining);
      grand.add(bucket, remaining);
    }

    // Sort: houses by total desc → tenants by total desc → bills oldest-first.
    const houseList = [...houses.values()]
      .sort((a, b) => b.buckets.total.cmp(a.buckets.total))
      .map((h) => ({
        houseId: h.houseId,
        houseName: h.houseName,
        totals: h.buckets.toJson(),
        tenants: [...h.tenants.values()]
          .sort((a, b) => b.buckets.total.cmp(a.buckets.total))
          .map((t) => ({
            tenancyId: t.tenancyId,
            tenantName: t.tenantName,
            movedOut: t.movedOut,
            totals: t.buckets.toJson(),
            bills: t.bills.sort((a, b) => b.daysPastDue - a.daysPastDue),
          })),
      }));

    return { totals: grand.toJson(), houses: houseList };
  }
}
```

> If `withDerivedStatus` does not expose `status === 'OVERDUE'` exactly as the dashboard uses it, fall back to computing overdue inline: `remaining.gt(0) && bill.dueDate.getTime() < today.getTime()`. Ground it before relying on the string.

- [ ] **Step 5: Implement the controller**

Create `backend/src/reports/reports.controller.ts`:

```ts
import { Controller, Get } from '@nestjs/common';
import { ApiBearerAuth, ApiOperation, ApiTags } from '@nestjs/swagger';
import { Role } from '@prisma/client';
import {
  CurrentUser,
  type AuthUser,
} from '../common/decorators/current-user.decorator';
import { Roles } from '../common/decorators/roles.decorator';
import { ReportsService } from './reports.service';

@ApiTags('reports')
@ApiBearerAuth()
@Controller('reports')
export class ReportsController {
  constructor(private readonly reports: ReportsService) {}

  @Roles(Role.OWNER)
  @Get('arrears')
  @ApiOperation({ summary: "A Pro owner's arrears aging (collections worklist)" })
  arrears(@CurrentUser() u: AuthUser) {
    return this.reports.arrears(u.id);
  }
}
```

> Ground the exact import paths for `CurrentUser`/`AuthUser`/`Roles` against an existing controller (e.g. `dashboard.controller.ts` or `ordering.controller.ts`) and match them.

- [ ] **Step 6: Implement the module + register it**

Create `backend/src/reports/reports.module.ts`:

```ts
import { Module } from '@nestjs/common';
import { PrismaModule } from '../prisma/prisma.module';
import { ReportsController } from './reports.controller';
import { ReportsService } from './reports.service';

@Module({
  imports: [PrismaModule],
  controllers: [ReportsController],
  providers: [ReportsService],
})
export class ReportsModule {}
```

> Ground how `DashboardModule` imports Prisma (it may rely on a global `PrismaModule` — if Prisma is `@Global()`, drop the `imports` line to match `dashboard.module.ts`). Then add `ReportsModule` to the `imports` array in `backend/src/app.module.ts` (mirror how `DashboardModule`/`OrderingModule` are registered).

- [ ] **Step 7: Run the spec — expect PASS**

Run: `cd backend && npx jest reports.service`
Expected: PASS (all cases).

- [ ] **Step 8: Build + full test + coverage**

Run: `cd backend && npm run build && npm test`
Expected: build clean; all suites green; coverage ≥ floor 41/40/46/42. (The e2e app-boot test will instantiate `ReportsModule` via `AppModule` — confirms DI wiring.)

- [ ] **Step 9: Commit**

```bash
git add backend/src/reports backend/src/app.module.ts
git commit -m "feat(api): arrears aging report — GET /reports/arrears (PRO, owner-scoped)"
```
(End the message with the two standard trailers.)

---

### Task 2: Flutter — domain models + repository

**Files:**
- Create: `app/lib/features/reports/domain/models.dart`
- Create: `app/lib/features/reports/data/reports_repository.dart`
- Test: `app/test/features/reports/reports_repository_test.dart`

**Interfaces:**
- Produces: `ArrearsReport`, `ArrearsHouse`, `ArrearsTenant`, `ArrearsBill`, `BucketTotals` (with `fromJson`); `reportsRepositoryProvider` (`Provider<ReportsRepository>`) and `ReportsRepository.arrears(): Future<ArrearsReport>` calling `GET /reports/arrears`.
- Consumes: `parseDecimal` (`core/utils/formats.dart`), `dioProvider` (`core/api/api_client.dart`).

- [ ] **Step 1: Write the failing repository test**

Create `app/test/features/reports/reports_repository_test.dart` (uses `test/helpers/fake_adapter.dart` — ground its API like the ordering repo test did):

```dart
import 'package:flutter_test/flutter_test.dart';
import 'package:boarding_house/features/reports/data/reports_repository.dart';
import '../../helpers/fake_adapter.dart';

void main() {
  late FakeAdapter adapter;
  late ReportsRepository repo;

  setUp(() {
    adapter = FakeAdapter();
    repo = ReportsRepository(dioWithAdapter(adapter));
  });

  test('GET /reports/arrears parses the nested shape + money + flags', () async {
    adapter.on('GET', '/reports/arrears', json: {
      'totals': {
        'byBucket': {'b1_30': '500.00', 'b31_60': '0.00', 'b61_90': '0.00', 'b90': '1500.00'},
        'total': '2000.00',
      },
      'houses': [
        {
          'houseId': 'h1', 'houseName': 'Sunrise House',
          'totals': {'byBucket': {'b1_30': '500.00', 'b31_60': '0.00', 'b61_90': '0.00', 'b90': '1500.00'}, 'total': '2000.00'},
          'tenants': [
            {
              'tenancyId': 't1', 'tenantName': 'Tina', 'movedOut': false,
              'totals': {'byBucket': {'b1_30': '500.00', 'b31_60': '0.00', 'b61_90': '0.00', 'b90': '1500.00'}, 'total': '2000.00'},
              'bills': [
                {'billId': 'b1', 'type': 'RENT', 'dueDate': '2026-05-01T00:00:00.000Z', 'daysPastDue': 100, 'bucket': 'b90', 'remaining': '1500.00'},
                {'billId': 'b2', 'type': 'RENT', 'dueDate': '2026-06-10T00:00:00.000Z', 'daysPastDue': 13, 'bucket': 'b1_30', 'remaining': '500.00'},
              ],
            },
            {
              'tenancyId': 't9', 'tenantName': null, 'movedOut': true,
              'totals': {'byBucket': {'b1_30': '0.00', 'b31_60': '0.00', 'b61_90': '0.00', 'b90': '0.00'}, 'total': '0.00'},
              'bills': [],
            },
          ],
        },
      ],
    });

    final r = await repo.arrears();
    expect(adapter.lastRequest.path, '/reports/arrears');
    expect(r.totals.total, 2000.0);
    expect(r.totals.byBucket.b90, 1500.0);
    expect(r.houses.single.houseName, 'Sunrise House');
    final t = r.houses.single.tenants.first;
    expect(t.tenantName, 'Tina');
    expect(t.movedOut, false);
    expect(t.bills.first.bucket, 'b90');
    expect(t.bills.first.daysPastDue, 100);
    expect(t.bills.first.remaining, 1500.0);
    expect(r.houses.single.tenants[1].tenantName, isNull);
    expect(r.houses.single.tenants[1].movedOut, true);
  });
}
```

- [ ] **Step 2: Run it — expect failure**

Run: `cd app && flutter test test/features/reports/reports_repository_test.dart`
Expected: FAIL — models/repo URI doesn't exist.

- [ ] **Step 3: Implement the models**

Create `app/lib/features/reports/domain/models.dart`:

```dart
import '../../../core/utils/formats.dart';

class BucketTotals {
  const BucketTotals({
    required this.b1_30,
    required this.b31_60,
    required this.b61_90,
    required this.b90,
  });

  factory BucketTotals.fromJson(Map<String, dynamic> json) => BucketTotals(
        b1_30: parseDecimal(json['b1_30']),
        b31_60: parseDecimal(json['b31_60']),
        b61_90: parseDecimal(json['b61_90']),
        b90: parseDecimal(json['b90']),
      );

  final double b1_30;
  final double b31_60;
  final double b61_90;
  final double b90;
}

class _Totals {
  static ({BucketTotals byBucket, double total}) parse(Map<String, dynamic> j) =>
      (
        byBucket: BucketTotals.fromJson(j['byBucket'] as Map<String, dynamic>),
        total: parseDecimal(j['total']),
      );
}

class ArrearsBill {
  const ArrearsBill({
    required this.billId,
    required this.type,
    required this.dueDate,
    required this.daysPastDue,
    required this.bucket,
    required this.remaining,
  });

  factory ArrearsBill.fromJson(Map<String, dynamic> json) => ArrearsBill(
        billId: json['billId'] as String,
        type: json['type'] as String,
        dueDate: DateTime.parse(json['dueDate'] as String),
        daysPastDue: json['daysPastDue'] as int,
        bucket: json['bucket'] as String,
        remaining: parseDecimal(json['remaining']),
      );

  final String billId;
  final String type;
  final DateTime dueDate;
  final int daysPastDue;
  final String bucket;
  final double remaining;
}

class ArrearsTenant {
  const ArrearsTenant({
    required this.tenancyId,
    required this.movedOut,
    required this.byBucket,
    required this.total,
    required this.bills,
    this.tenantName,
  });

  factory ArrearsTenant.fromJson(Map<String, dynamic> json) {
    final t = _Totals.parse(json['totals'] as Map<String, dynamic>);
    return ArrearsTenant(
      tenancyId: json['tenancyId'] as String,
      tenantName: json['tenantName'] as String?,
      movedOut: json['movedOut'] as bool? ?? false,
      byBucket: t.byBucket,
      total: t.total,
      bills: [
        for (final b in (json['bills'] as List? ?? []))
          ArrearsBill.fromJson(b as Map<String, dynamic>),
      ],
    );
  }

  final String tenancyId;
  final String? tenantName;
  final bool movedOut;
  final BucketTotals byBucket;
  final double total;
  final List<ArrearsBill> bills;
}

class ArrearsHouse {
  const ArrearsHouse({
    required this.houseId,
    required this.houseName,
    required this.byBucket,
    required this.total,
    required this.tenants,
  });

  factory ArrearsHouse.fromJson(Map<String, dynamic> json) {
    final t = _Totals.parse(json['totals'] as Map<String, dynamic>);
    return ArrearsHouse(
      houseId: json['houseId'] as String,
      houseName: json['houseName'] as String,
      byBucket: t.byBucket,
      total: t.total,
      tenants: [
        for (final x in (json['tenants'] as List? ?? []))
          ArrearsTenant.fromJson(x as Map<String, dynamic>),
      ],
    );
  }

  final String houseId;
  final String houseName;
  final BucketTotals byBucket;
  final double total;
  final List<ArrearsTenant> tenants;
}

class ArrearsReport {
  const ArrearsReport({
    required this.byBucket,
    required this.total,
    required this.houses,
  });

  factory ArrearsReport.fromJson(Map<String, dynamic> json) {
    final t = _Totals.parse(json['totals'] as Map<String, dynamic>);
    return ArrearsReport(
      byBucket: t.byBucket,
      total: t.total,
      houses: [
        for (final h in (json['houses'] as List? ?? []))
          ArrearsHouse.fromJson(h as Map<String, dynamic>),
      ],
    );
  }

  final BucketTotals byBucket;
  final double total;
  final List<ArrearsHouse> houses;

  bool get isEmpty => houses.isEmpty;
}
```

> The test references `r.totals.total` / `r.totals.byBucket` but the model flattens totals onto the object (`r.total`, `r.byBucket`). **Pick ONE shape and make the test match the model.** Recommended: keep the model flat (`report.total`, `report.byBucket`, `house.total`, `tenant.total`) and update the Step-1 test assertions to `r.total`, `r.byBucket.b90`, `t.total` accordingly before running Step 4. (This note exists because the test was drafted against the API's nested JSON; the Dart model flattens it.)

- [ ] **Step 4: Implement the repository**

Create `app/lib/features/reports/data/reports_repository.dart`:

```dart
import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/api/api_client.dart';
import '../domain/models.dart';

final reportsRepositoryProvider = Provider<ReportsRepository>(
  (ref) => ReportsRepository(ref.watch(dioProvider)),
);

class ReportsRepository {
  ReportsRepository(this._dio);
  final Dio _dio;

  Future<ArrearsReport> arrears() async {
    final res = await _dio.get('/reports/arrears');
    return ArrearsReport.fromJson(res.data as Map<String, dynamic>);
  }
}
```

- [ ] **Step 5: Align the test to the flat model + run — expect PASS**

Update the Step-1 assertions to the flat accessors (`r.total`, `r.byBucket.b90`, `t.total`), then:
Run: `cd app && flutter test test/features/reports/reports_repository_test.dart`
Expected: PASS.

- [ ] **Step 6: Analyze (whole app) + commit**

Run: `cd app && flutter analyze` → clean except the 2 known deprecations.
```bash
git add app/lib/features/reports/domain app/lib/features/reports/data app/test/features/reports
git commit -m "feat(app): arrears report models + repository"
```
(Two trailers.)

---

### Task 3: Flutter — provider + Arrears Aging screen

**Files:**
- Create: `app/lib/features/reports/application/reports_providers.dart` (+ generated `.g.dart`)
- Create: `app/lib/features/reports/presentation/arrears_aging_screen.dart`

**Interfaces:**
- Produces: `arrearsReportProvider` (`@riverpod Future<ArrearsReport> arrearsReport(Ref ref)`); `ArrearsAgingScreen` (a `ConsumerWidget`).
- Consumes: `reportsRepositoryProvider`, the Task-2 models, `formatPeso`, `context.colors`, `SkeletonList`, `ErrorRetryView`, `EmptyStateView`, go_router (for per-bill deep-link).

- [ ] **Step 1: Implement the provider**

Create `app/lib/features/reports/application/reports_providers.dart` (mirror `features/bills/application/bills_providers.dart`):

```dart
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../data/reports_repository.dart';
import '../domain/models.dart';

part 'reports_providers.g.dart';

@riverpod
Future<ArrearsReport> arrearsReport(Ref ref) {
  return ref.watch(reportsRepositoryProvider).arrears();
}
```

Run: `cd app && dart run build_runner build --delete-conflicting-outputs` (generates `reports_providers.g.dart`).

- [ ] **Step 2: Implement the screen**

Create `app/lib/features/reports/presentation/arrears_aging_screen.dart`. A `ConsumerWidget` watching `arrearsReportProvider`, with `SkeletonList`/`ErrorRetryView`/`EmptyStateView`/`RefreshIndicator` per the app convention (mirror `bill_detail_screen.dart`'s `.when`). Render expandable house tiles (`ExpansionTile`) → tenant tiles → per-bill rows. Show per-row buckets with the `90+` emphasized via `context.colors.danger`; `movedOut` tenants get a small badge; money via `formatPeso` with tabular figures; per-bill rows `onTap` → `context.push('/o/bills/bill/${bill.billId}')`.

```dart
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/utils/formats.dart';
import '../../../core/widgets/async_states.dart';
import '../../../core/widgets/skeleton.dart';
import '../application/reports_providers.dart';
import '../domain/models.dart';

const _bucketLabels = ['0–30', '31–60', '61–90', '90+'];

List<double> _row(BucketTotals b) => [b.b1_30, b.b31_60, b.b61_90, b.b90];

class ArrearsAgingScreen extends ConsumerWidget {
  const ArrearsAgingScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final report = ref.watch(arrearsReportProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('Arrears aging')),
      body: report.when(
        loading: () => const SkeletonList(rows: 5),
        error: (e, _) => ErrorRetryView(
          error: e,
          onRetry: () => ref.invalidate(arrearsReportProvider),
        ),
        data: (r) => r.isEmpty
            ? const EmptyStateView(
                icon: Icons.verified_outlined,
                title: 'No arrears',
                message: 'Everyone’s paid up — no overdue balances.',
              )
            : RefreshIndicator(
                onRefresh: () => ref.refresh(arrearsReportProvider.future),
                child: ListView(
                  children: [
                    _TotalsHeader(byBucket: r.byBucket, total: r.total),
                    for (final h in r.houses) _HouseTile(house: h),
                  ],
                ),
              ),
      ),
    );
  }
}

class _TotalsHeader extends StatelessWidget {
  const _TotalsHeader({required this.byBucket, required this.total});
  final BucketTotals byBucket;
  final double total;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final vals = _row(byBucket);
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Total overdue ${formatPeso(total)}',
              style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 18)),
          const SizedBox(height: 8),
          Row(
            children: [
              for (var i = 0; i < 4; i++)
                Expanded(
                  child: Column(
                    children: [
                      Text(_bucketLabels[i],
                          style: TextStyle(color: colors.textSecondary, fontSize: 12)),
                      Text(formatPeso(vals[i]),
                          style: TextStyle(
                            fontFeatures: const [],
                            color: i == 3 && vals[i] > 0 ? colors.danger : colors.textPrimary,
                            fontWeight: FontWeight.w600,
                          )),
                    ],
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _HouseTile extends StatelessWidget {
  const _HouseTile({required this.house});
  final ArrearsHouse house;

  @override
  Widget build(BuildContext context) {
    return ExpansionTile(
      title: Text(house.houseName,
          style: const TextStyle(fontWeight: FontWeight.w600)),
      subtitle: Text('Overdue ${formatPeso(house.total)}'),
      children: [for (final t in house.tenants) _TenantTile(tenant: t)],
    );
  }
}

class _TenantTile extends StatelessWidget {
  const _TenantTile({required this.tenant});
  final ArrearsTenant tenant;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return ExpansionTile(
      tilePadding: const EdgeInsets.only(left: 32, right: 16),
      title: Row(
        children: [
          Expanded(child: Text(tenant.tenantName ?? 'Unclaimed tenancy')),
          if (tenant.movedOut)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
              decoration: BoxDecoration(
                color: colors.textSecondary.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(999),
              ),
              child: Text('Moved out',
                  style: TextStyle(fontSize: 11, color: colors.textSecondary)),
            ),
        ],
      ),
      subtitle: Text('Owes ${formatPeso(tenant.total)}'),
      children: [
        for (final b in tenant.bills)
          ListTile(
            contentPadding: const EdgeInsets.only(left: 48, right: 16),
            title: Text('${b.type} · due ${formatDate(b.dueDate)}'),
            subtitle: Text('${b.daysPastDue} days overdue',
                style: TextStyle(
                    color: b.bucket == 'b90' ? colors.danger : colors.textSecondary)),
            trailing: Text(formatPeso(b.remaining),
                style: const TextStyle(fontWeight: FontWeight.w600)),
            onTap: () => context.push('/o/bills/bill/${b.billId}'),
          ),
      ],
    );
  }
}
```

> Ground `formatDate` exists in `core/utils/formats.dart` (it does). Confirm `EmptyStateView`/`ErrorRetryView`/`SkeletonList` constructor params against `async_states.dart`/`skeleton.dart` and adjust if needed.

- [ ] **Step 3: Analyze (whole app) + commit**

Run: `cd app && flutter analyze` → clean except the 2 known deprecations.
Run: `cd app && flutter test` → full suite green.
```bash
git add app/lib/features/reports/application app/lib/features/reports/presentation
git commit -m "feat(app): arrears aging screen + provider"
```
(Two trailers.)

---

### Task 4: Flutter — dashboard entry + route + full verification

**Files:**
- Modify: `app/lib/features/dashboard/presentation/widgets/attention_list.dart` (overdue row destination)
- Modify: `app/lib/core/router/app_router.dart` (register `/o/dashboard/arrears`)

**Interfaces:**
- Consumes: `ArrearsAgingScreen` (Task 3).

- [ ] **Step 1: Register the route**

In `app_router.dart`, add a child route to the owner `/o/dashboard` `GoRoute` (sibling of the existing `upgrade` child), matching the transition used by the dashboard's other deep-links (the overdue row currently pushes `/o/bills?status=OVERDUE` which uses `bubbleRevealPage`; use `bubbleRevealPage` here too):

```dart
// inside the /o/dashboard GoRoute's routes: [ ... ] (alongside 'upgrade')
GoRoute(
  path: 'arrears',
  pageBuilder: (context, state) => bubbleRevealPage(
    state: state,
    child: const ArrearsAgingScreen(),
  ),
),
```

Add the import for `ArrearsAgingScreen` at the top of `app_router.dart`.

- [ ] **Step 2: Repoint the dashboard overdue row**

In `app/lib/features/dashboard/presentation/widgets/attention_list.dart`, change the overdue row's `onTap` (currently `context.push('/o/bills?status=OVERDUE')`) to open the richer aging report:

```dart
// was: onTap: () => context.push('/o/bills?status=OVERDUE'),
onTap: () => context.push('/o/dashboard/arrears'),
```

(The aging report is a strict superset of the flat OVERDUE bills list — it shows the same overdue bills, organized + aged + drillable to each bill. The flat `/o/bills?status=OVERDUE` route stays registered and reachable elsewhere; only the dashboard attention row is repointed.)

- [ ] **Step 3: Full analyze**

Run: `cd app && flutter analyze`
Expected: "No issues found!" except the 2 known `pill_nav_bar_test.dart` deprecations.

- [ ] **Step 4: Full test suite**

Run: `cd app && flutter test`
Expected: all green (incl. the new reports repo test).

- [ ] **Step 5: Manual smoke on the physical device** (per `CLAUDE.md` — never an emulator)

```bash
adb devices && adb reverse tcp:3001 tcp:3001
cd app && flutter run --dart-define=API_BASE_URL=http://127.0.0.1:3001
```
With a PRO owner who has overdue bills (incl. one moved-out tenant who still owes): dashboard → tap the **Overdue bills** row → Arrears aging screen → totals header + per-house expand → tenant expand (moved-out badge) → tap a bill → lands on owner bill detail. A non-PRO owner never sees the dashboard (already gated). Empty case (no arrears) shows the "No arrears" state.

- [ ] **Step 6: Commit**

```bash
git add app/lib/core/router/app_router.dart app/lib/features/dashboard/presentation/widgets/attention_list.dart
git commit -m "feat(app): wire arrears aging route + dashboard entry"
```
(Two trailers.)

---

## Self-Review (against PHASE3.md §2)

- **Wedge = arrears aging** → Tasks 1–4. ✓
- **House → tenant → bills drill-down** → service grouping (T1) + nested models (T2) + ExpansionTile screen (T3). ✓
- **Bill remaining bucketed by days past due; buckets 1–30/31–60/61–90/90+; no current column** → `bucketFor` + inclusion rule (T1), boundary spec tests (28/30/31/60/61/90/91). ✓
- **Include only remaining>0, not voided, past due** → `derived.status === 'OVERDUE' && remaining.gt(0)`, `voidedAt: null` (T1) + exclusion tests. ✓
- **Include moved-out (archived) tenants, flagged** → no tenancy-status filter + `movedOut` (T1) + test; badge in UI (T3). ✓
- **Owner-only, PRO-gated, no IDOR** → `@Roles(OWNER)` + tier check + owner-scoped query (T1) + 403 test + scope test. ✓
- **New `reports/` backend module + `GET /reports/arrears`** → T1. ✓
- **New Flutter `features/reports/` + screen reached from dashboard overdue card; per-bill deep-link to owner bill detail** → T2/T3/T4 (repoint overdue row; `/o/bills/bill/:id`). ✓
- **No schema change / no export** → no migration; export absent. ✓
- **Money Decimal/₱, Manila dates, coverage floor** → reused dashboard primitives; `.toFixed(2)` edge; floor checked T1. ✓

**Type consistency:** backend `ArrearsReport.totals.{byBucket,total}` (nested) vs Flutter model **flattened** to `report.byBucket`/`report.total` (and same for house/tenant) — this divergence is called out explicitly in Task 2 Step 3 with the instruction to align the test to the flat model. Bucket keys `b1_30/b31_60/b61_90/b90` are identical across backend, JSON, and Flutter. `bucket` is carried as a `String` in Flutter (compared against `'b90'`), matching the backend's `BucketKey` string values.

**Known grounding items for implementers (flagged inline, not placeholders):**
1. `withDerivedStatus` return shape + `'OVERDUE'` string (T1 grounding note; inline fallback provided).
2. Whether `PrismaModule` is `@Global()` (drop `imports` in `reports.module.ts` if so) — T1 Step 6.
3. `FakeAdapter` helper property names — T2 Step 1.
4. `EmptyStateView`/`ErrorRetryView`/`SkeletonList` constructor params — T3.
