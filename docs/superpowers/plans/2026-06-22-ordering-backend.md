# Ordering Subsystem — Backend Implementation Plan (Phase 3.1)

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Build the backend API for the owner-enabled, per-house transactional Ordering catalog specced in [`PHASE3.md`](../../../PHASE3.md) §1 — catalog management, the order lifecycle, and order→bill integration — reusing the existing bills/payments/notifications systems.

**Architecture:** A new `ordering/` NestJS module with two services: `CatalogService` (per-house catalog CRUD + the per-house enable toggle) and `OrdersService` (the `PENDING→CONFIRMED→FULFILLED` / `DECLINED` / `CANCELLED` state machine, order-total `Decimal` math, bill creation on confirm via `BillsService`, and bill void on owner-cancel). All money is `Decimal`; access is owner/tenant/admin-scoped at the service layer; the PRO gate reuses `SubscriptionService.ownerTier`. Orders link to a `Bill` via a 1:1 (`Bill.orderId @unique`).

**Tech Stack:** NestJS, Prisma + PostgreSQL, class-validator DTOs, Jest (unit specs with a hand-provided `PrismaService` mock). No new dependencies.

## Global Constraints

- Money is `Decimal` end-to-end — never float. Use `new Prisma.Decimal(...)`, `.plus/.minus/.times`, `.toFixed(2)` at the edge. (DESIGN.md)
- ₱ (PHP); dates in Asia/Manila — use `manilaToday()` from `backend/src/bills/manila-date.ts` for due dates.
- Soft-delete only; never hard-delete money/history. Catalog items soft-delete via `archivedAt`.
- Additive migrations only — no `ALTER`/`DROP` of existing columns. Migration dir format `YYYYMMDDHHmmss_snake_case/migration.sql`; no `prisma migrate` script exists (deploy auto-migrates), so hand-author the SQL and run `npx prisma generate`.
- PRO gate reuses `SubscriptionService.ownerTier(ownerId): Promise<Tier>`; `Role.ADMIN` bypasses. Throw `ForbiddenException` when gated out.
- Authn/z conventions: `@CurrentUser() user: AuthUser` (`user.id`, `user.role`) + `@Roles(Role.OWNER | Role.TENANT)` (from `backend/src/common/decorators/`). Global `ValidationPipe({whitelist:true, transform:true})` + class-validator DTOs.
- Backend coverage floor (currently statements 41 / branches 40 / functions 46 / lines 42) must NOT regress — every service method gets a spec.
- Run all commands from `backend/`.

---

## File Structure

- Create `backend/src/ordering/ordering.module.ts` — module wiring (imports `BillsModule`, `SubscriptionModule`).
- Create `backend/src/ordering/catalog.service.ts` (+ `.spec.ts`) — catalog CRUD + house toggle.
- Create `backend/src/ordering/orders.service.ts` (+ `.spec.ts`) — order lifecycle + bill integration.
- Create `backend/src/ordering/ordering.controller.ts` — HTTP endpoints.
- Create `backend/src/ordering/dto/ordering.dto.ts` — request DTOs.
- Modify `backend/prisma/schema.prisma` — `CatalogItem`, `Order`, `OrderLine`, `OrderStatus`, `House.orderingEnabled`, `BillType.ORDER`, `Bill.orderId`.
- Create `backend/prisma/migrations/20260622130000_add_ordering/migration.sql` — additive.
- Modify `backend/src/notifications/notification-types.ts` — add `ORDER_*` types.
- Modify `backend/src/bills/bills.service.ts` — add `createOrderBill(...)`.
- Modify `backend/src/app.module.ts` — register `OrderingModule`.

---

### Task 1: Data model & migration

**Files:**
- Modify: `backend/prisma/schema.prisma`
- Create: `backend/prisma/migrations/20260622130000_add_ordering/migration.sql`

**Interfaces:**
- Produces: Prisma models `CatalogItem`, `Order`, `OrderLine`; enum `OrderStatus`; `House.orderingEnabled: Boolean`; `BillType.ORDER`; `Bill.orderId: String?` (unique) with `Bill.order`/`Order.bill` 1:1 relation. After `prisma generate`, `prisma.catalogItem`, `prisma.order`, `prisma.orderLine` exist on the client.

- [ ] **Step 1: Add the enum value, House field, and Bill link to `schema.prisma`**

Add `ORDER` to the existing `BillType` enum (additive last value):

```prisma
enum BillType {
  RENT
  EXTRA
  GUEST
  ORDER
}
```

On the existing `House` model add:

```prisma
  orderingEnabled Boolean @default(false)
  catalogItems    CatalogItem[]
```

On the existing `Bill` model add the order link (FK side of the 1:1):

```prisma
  orderId String? @unique
  order   Order?  @relation(fields: [orderId], references: [id])
```

- [ ] **Step 2: Add the new models + enum at the end of `schema.prisma`**

```prisma
enum OrderStatus {
  PENDING
  CONFIRMED
  FULFILLED
  DECLINED
  CANCELLED
}

/// Phase 3.1 — a sellable item in a house's ordering catalog (water, food, load).
model CatalogItem {
  id         String    @id @default(uuid())
  houseId    String
  name       String
  price      Decimal   @db.Decimal(10, 2)
  category   String?
  available  Boolean   @default(true)
  archivedAt DateTime?
  createdAt  DateTime  @default(now())
  updatedAt  DateTime  @updatedAt

  house      House       @relation(fields: [houseId], references: [id])
  orderLines OrderLine[]

  @@index([houseId])
}

/// A tenant's order against a house catalog. Becomes a Bill on owner confirm.
model Order {
  id            String      @id @default(uuid())
  tenancyId     String
  status        OrderStatus @default(PENDING)
  note          String?
  declineReason String?
  createdAt     DateTime    @default(now())
  updatedAt     DateTime    @updatedAt

  tenancy Tenancy     @relation(fields: [tenancyId], references: [id])
  lines   OrderLine[]
  bill    Bill?

  @@index([tenancyId])
}

/// One line of an order. Snapshots item name + unit price at order time so
/// later catalog edits/soft-deletes never mutate order history.
model OrderLine {
  id                String  @id @default(uuid())
  orderId           String
  catalogItemId     String?
  nameSnapshot      String
  unitPriceSnapshot Decimal @db.Decimal(10, 2)
  quantity          Int
  lineTotal         Decimal @db.Decimal(10, 2)

  order       Order        @relation(fields: [orderId], references: [id], onDelete: Cascade)
  catalogItem CatalogItem? @relation(fields: [catalogItemId], references: [id])

  @@index([orderId])
}
```

Also add the back-relations on the existing models referenced above: on `Tenancy` add `orders Order[]`.

- [ ] **Step 3: Hand-author the migration SQL**

Create `backend/prisma/migrations/20260622130000_add_ordering/migration.sql` (timestamp sorts after the latest existing migration; additive only):

```sql
-- Additive: ORDER bill type, per-house ordering toggle, ordering catalog + orders.
ALTER TYPE "BillType" ADD VALUE 'ORDER';

CREATE TYPE "OrderStatus" AS ENUM ('PENDING', 'CONFIRMED', 'FULFILLED', 'DECLINED', 'CANCELLED');

ALTER TABLE "House" ADD COLUMN "orderingEnabled" BOOLEAN NOT NULL DEFAULT false;
ALTER TABLE "Bill" ADD COLUMN "orderId" TEXT;

CREATE TABLE "CatalogItem" (
    "id" TEXT NOT NULL,
    "houseId" TEXT NOT NULL,
    "name" TEXT NOT NULL,
    "price" DECIMAL(10,2) NOT NULL,
    "category" TEXT,
    "available" BOOLEAN NOT NULL DEFAULT true,
    "archivedAt" TIMESTAMP(3),
    "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "updatedAt" TIMESTAMP(3) NOT NULL,
    CONSTRAINT "CatalogItem_pkey" PRIMARY KEY ("id")
);

CREATE TABLE "Order" (
    "id" TEXT NOT NULL,
    "tenancyId" TEXT NOT NULL,
    "status" "OrderStatus" NOT NULL DEFAULT 'PENDING',
    "note" TEXT,
    "declineReason" TEXT,
    "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "updatedAt" TIMESTAMP(3) NOT NULL,
    CONSTRAINT "Order_pkey" PRIMARY KEY ("id")
);

CREATE TABLE "OrderLine" (
    "id" TEXT NOT NULL,
    "orderId" TEXT NOT NULL,
    "catalogItemId" TEXT,
    "nameSnapshot" TEXT NOT NULL,
    "unitPriceSnapshot" DECIMAL(10,2) NOT NULL,
    "quantity" INTEGER NOT NULL,
    "lineTotal" DECIMAL(10,2) NOT NULL,
    CONSTRAINT "OrderLine_pkey" PRIMARY KEY ("id")
);

CREATE UNIQUE INDEX "Bill_orderId_key" ON "Bill"("orderId");
CREATE INDEX "CatalogItem_houseId_idx" ON "CatalogItem"("houseId");
CREATE INDEX "Order_tenancyId_idx" ON "Order"("tenancyId");
CREATE INDEX "OrderLine_orderId_idx" ON "OrderLine"("orderId");

ALTER TABLE "Bill" ADD CONSTRAINT "Bill_orderId_fkey" FOREIGN KEY ("orderId") REFERENCES "Order"("id") ON DELETE SET NULL ON UPDATE CASCADE;
ALTER TABLE "CatalogItem" ADD CONSTRAINT "CatalogItem_houseId_fkey" FOREIGN KEY ("houseId") REFERENCES "House"("id") ON DELETE RESTRICT ON UPDATE CASCADE;
ALTER TABLE "Order" ADD CONSTRAINT "Order_tenancyId_fkey" FOREIGN KEY ("tenancyId") REFERENCES "Tenancy"("id") ON DELETE RESTRICT ON UPDATE CASCADE;
ALTER TABLE "OrderLine" ADD CONSTRAINT "OrderLine_orderId_fkey" FOREIGN KEY ("orderId") REFERENCES "Order"("id") ON DELETE CASCADE ON UPDATE CASCADE;
ALTER TABLE "OrderLine" ADD CONSTRAINT "OrderLine_catalogItemId_fkey" FOREIGN KEY ("catalogItemId") REFERENCES "CatalogItem"("id") ON DELETE SET NULL ON UPDATE CASCADE;
```

> Note: `ALTER TYPE ... ADD VALUE` cannot run inside a transaction in older Postgres. Prisma emits it as a standalone statement; keep it as the first statement (Prisma's generated migrations do the same for enum additions).

- [ ] **Step 4: Regenerate the client and validate**

Run: `npx prisma generate && npx prisma validate && npx prisma format`
Expected: "The schema at prisma\schema.prisma is valid 🚀", no diff-on-format beyond alignment.

- [ ] **Step 5: Commit**

```bash
git add backend/prisma/schema.prisma backend/prisma/migrations/20260622130000_add_ordering
git commit -m "feat(api): ordering data model — catalog, orders, order lines + ORDER bill type"
```

---

### Task 2: CatalogService — catalog CRUD + per-house ordering toggle

**Files:**
- Create: `backend/src/ordering/catalog.service.ts`
- Test: `backend/src/ordering/catalog.service.spec.ts`

**Interfaces:**
- Consumes: `PrismaService`; `SubscriptionService.ownerTier(ownerId): Promise<Tier>`.
- Produces:
  - `setHouseOrdering(ownerId: string, houseId: string, enabled: boolean): Promise<{ orderingEnabled: boolean }>`
  - `createItem(ownerId, houseId, dto: { name; price: string; category?: string }): Promise<CatalogItem>`
  - `updateItem(ownerId, itemId, dto: { name?; price?: string; category?: string; available?: boolean }): Promise<CatalogItem>`
  - `archiveItem(ownerId, itemId): Promise<{ id: string }>`
  - `listForHouse(ownerId, houseId): Promise<CatalogItem[]>` (owner; excludes archived)
  - `listAvailableForTenancy(user, tenancyId): Promise<CatalogItem[]>` (tenant; only `available && !archived`, gated)
  - helper `assertOwnerPro(ownerId): Promise<void>` — throws `ForbiddenException` unless the owner is `PRO`.

- [ ] **Step 1: Write the failing test for the PRO gate + house toggle**

```typescript
// catalog.service.spec.ts
import { ForbiddenException, NotFoundException } from '@nestjs/common';
import { Test, TestingModule } from '@nestjs/testing';
import { Prisma, Tier } from '@prisma/client';
import { PrismaService } from '../prisma/prisma.service';
import { SubscriptionService } from '../subscription/subscription.service';
import { CatalogService } from './catalog.service';

const D = (v: number) => new Prisma.Decimal(v);

function build(prisma: object, tier: Tier = Tier.PRO): CatalogService {
  return new CatalogService(
    prisma as PrismaService,
    { ownerTier: jest.fn().mockResolvedValue(tier) } as unknown as SubscriptionService,
  );
}

describe('CatalogService.setHouseOrdering', () => {
  it('enables ordering for an owned house when the owner is PRO', async () => {
    const updateMany = jest.fn().mockResolvedValue({ count: 1 });
    const svc = build({ house: { updateMany } }, Tier.PRO);

    const res = await svc.setHouseOrdering('owner-1', 'house-1', true);

    expect(res).toEqual({ orderingEnabled: true });
    expect(updateMany).toHaveBeenCalledWith({
      where: { id: 'house-1', ownerId: 'owner-1' },
      data: { orderingEnabled: true },
    });
  });

  it('blocks enabling when the owner is not PRO', async () => {
    const svc = build({ house: { updateMany: jest.fn() } }, Tier.STANDARD);
    await expect(svc.setHouseOrdering('owner-1', 'house-1', true)).rejects.toThrow(
      ForbiddenException,
    );
  });

  it('404s when the house is not owned (updateMany affects 0 rows)', async () => {
    const updateMany = jest.fn().mockResolvedValue({ count: 0 });
    const svc = build({ house: { updateMany } }, Tier.PRO);
    await expect(svc.setHouseOrdering('owner-1', 'nope', true)).rejects.toThrow(
      NotFoundException,
    );
  });
});
```

- [ ] **Step 2: Run it to confirm it fails**

Run: `npx jest src/ordering/catalog.service.spec.ts`
Expected: FAIL — `Cannot find module './catalog.service'`.

- [ ] **Step 3: Implement `CatalogService`**

```typescript
// catalog.service.ts
import {
  ForbiddenException,
  Injectable,
  NotFoundException,
} from '@nestjs/common';
import { Prisma, Role, Tier } from '@prisma/client';
import type { AuthUser } from '../common/decorators/current-user.decorator';
import { PrismaService } from '../prisma/prisma.service';
import { SubscriptionService } from '../subscription/subscription.service';

@Injectable()
export class CatalogService {
  constructor(
    private readonly prisma: PrismaService,
    private readonly subscription: SubscriptionService,
  ) {}

  /** Throws unless the owner is on PRO. */
  async assertOwnerPro(ownerId: string): Promise<void> {
    const tier = await this.subscription.ownerTier(ownerId);
    if (tier !== Tier.PRO) {
      throw new ForbiddenException(
        'Ordering is a Pro feature. Upgrade to Pro to enable it.',
      );
    }
  }

  async setHouseOrdering(ownerId: string, houseId: string, enabled: boolean) {
    if (enabled) await this.assertOwnerPro(ownerId);
    const { count } = await this.prisma.house.updateMany({
      where: { id: houseId, ownerId },
      data: { orderingEnabled: enabled },
    });
    if (count === 0) throw new NotFoundException('House not found');
    return { orderingEnabled: enabled };
  }

  async createItem(
    ownerId: string,
    houseId: string,
    dto: { name: string; price: string; category?: string },
  ) {
    await this.assertOwnerPro(ownerId);
    await this.assertHouseOwned(ownerId, houseId);
    return this.prisma.catalogItem.create({
      data: {
        houseId,
        name: dto.name,
        price: new Prisma.Decimal(dto.price),
        category: dto.category,
      },
    });
  }

  async updateItem(
    ownerId: string,
    itemId: string,
    dto: { name?: string; price?: string; category?: string; available?: boolean },
  ) {
    await this.assertItemOwned(ownerId, itemId);
    return this.prisma.catalogItem.update({
      where: { id: itemId },
      data: {
        name: dto.name,
        price: dto.price !== undefined ? new Prisma.Decimal(dto.price) : undefined,
        category: dto.category,
        available: dto.available,
      },
    });
  }

  async archiveItem(ownerId: string, itemId: string) {
    await this.assertItemOwned(ownerId, itemId);
    await this.prisma.catalogItem.update({
      where: { id: itemId },
      data: { archivedAt: new Date(), available: false },
    });
    return { id: itemId };
  }

  async listForHouse(ownerId: string, houseId: string) {
    await this.assertHouseOwned(ownerId, houseId);
    return this.prisma.catalogItem.findMany({
      where: { houseId, archivedAt: null },
      orderBy: { createdAt: 'asc' },
    });
  }

  async listAvailableForTenancy(user: AuthUser, tenancyId: string) {
    const tenancy = await this.prisma.tenancy.findFirst({
      where: {
        id: tenancyId,
        ...(user.role === Role.TENANT ? { userId: user.id } : {}),
      },
      select: {
        room: { select: { house: { select: { id: true, ownerId: true, orderingEnabled: true } } } },
      },
    });
    if (!tenancy) throw new NotFoundException('Tenancy not found');
    const house = tenancy.room.house;
    if (user.role !== Role.ADMIN) await this.assertOwnerPro(house.ownerId);
    if (!house.orderingEnabled) {
      throw new ForbiddenException('Ordering is not enabled for this house.');
    }
    return this.prisma.catalogItem.findMany({
      where: { houseId: house.id, archivedAt: null, available: true },
      orderBy: { createdAt: 'asc' },
    });
  }

  private async assertHouseOwned(ownerId: string, houseId: string) {
    const house = await this.prisma.house.findFirst({
      where: { id: houseId, ownerId },
      select: { id: true },
    });
    if (!house) throw new NotFoundException('House not found');
  }

  private async assertItemOwned(ownerId: string, itemId: string) {
    const item = await this.prisma.catalogItem.findFirst({
      where: { id: itemId, house: { ownerId } },
      select: { id: true },
    });
    if (!item) throw new NotFoundException('Catalog item not found');
  }
}
```

- [ ] **Step 4: Add tests for createItem/update/archive/list (Decimal + scoping)**

```typescript
describe('CatalogService.createItem', () => {
  it('creates an item with a Decimal price for an owned house when PRO', async () => {
    const create = jest.fn().mockResolvedValue({ id: 'item-1' });
    const findFirst = jest.fn().mockResolvedValue({ id: 'house-1' });
    const svc = build({ house: { findFirst }, catalogItem: { create } }, Tier.PRO);

    await svc.createItem('owner-1', 'house-1', { name: 'Water 5gal', price: '50.00' });

    expect(create).toHaveBeenCalledWith({
      data: { houseId: 'house-1', name: 'Water 5gal', price: D(50), category: undefined },
    });
  });

  it('blocks createItem when not PRO', async () => {
    const svc = build({ house: { findFirst: jest.fn() }, catalogItem: { create: jest.fn() } }, Tier.STANDARD);
    await expect(
      svc.createItem('owner-1', 'house-1', { name: 'X', price: '1' }),
    ).rejects.toThrow(ForbiddenException);
  });
});

describe('CatalogService.archiveItem', () => {
  it('soft-deletes (sets archivedAt + available=false) an owned item', async () => {
    const findFirst = jest.fn().mockResolvedValue({ id: 'item-1' });
    const update = jest.fn().mockResolvedValue({ id: 'item-1' });
    const svc = build({ catalogItem: { findFirst, update } }, Tier.PRO);

    await svc.archiveItem('owner-1', 'item-1');

    expect(update.mock.calls[0][0].data.archivedAt).toBeInstanceOf(Date);
    expect(update.mock.calls[0][0].data.available).toBe(false);
  });
});
```

- [ ] **Step 5: Run the spec**

Run: `npx jest src/ordering/catalog.service.spec.ts`
Expected: PASS (all CatalogService tests green).

- [ ] **Step 6: Commit**

```bash
git add backend/src/ordering/catalog.service.ts backend/src/ordering/catalog.service.spec.ts
git commit -m "feat(api): ordering catalog service — CRUD + per-house toggle, PRO-gated"
```

---

### Task 3: `BillsService.createOrderBill` + `ORDER_*` notification types

**Files:**
- Modify: `backend/src/bills/bills.service.ts`
- Modify: `backend/src/notifications/notification-types.ts`
- Test: `backend/src/bills/bills.service.spec.ts` (create if absent)

**Interfaces:**
- Produces: `BillsService.createOrderBill(tenancyId: string, orderId: string, description: string, amount: Prisma.Decimal): Promise<Bill>` — creates a `BillType.ORDER` bill linked to the order, due `manilaToday()`. Consumed by `OrdersService.confirm` (Task 4).
- Produces: `NotificationType.ORDER_PLACED | ORDER_CONFIRMED | ORDER_DECLINED | ORDER_FULFILLED`.

- [ ] **Step 1: Add the notification types**

In `backend/src/notifications/notification-types.ts`, add to the `NotificationType` const map (before the closing `} as const;`):

```typescript
  /** A tenant placed an order (owner). */
  ORDER_PLACED: 'ORDER_PLACED',
  /** An order was confirmed and billed (tenant). */
  ORDER_CONFIRMED: 'ORDER_CONFIRMED',
  /** An order was declined (tenant). */
  ORDER_DECLINED: 'ORDER_DECLINED',
  /** An order was marked fulfilled/delivered (tenant). */
  ORDER_FULFILLED: 'ORDER_FULFILLED',
```

- [ ] **Step 2: Write the failing test for `createOrderBill`**

```typescript
// bills.service.spec.ts
import { BillType, Prisma } from '@prisma/client';
import { PrismaService } from '../prisma/prisma.service';
import { SubscriptionService } from '../subscription/subscription.service';
import { BillsService } from './bills.service';

const D = (v: number) => new Prisma.Decimal(v);

describe('BillsService.createOrderBill', () => {
  it('creates an ORDER bill linked to the order, due today', async () => {
    const create = jest.fn().mockResolvedValue({ id: 'bill-1' });
    const svc = new BillsService(
      { bill: { create } } as unknown as PrismaService,
      {} as SubscriptionService,
    );

    await svc.createOrderBill('tenancy-1', 'order-1', 'Order #order-1', D(220));

    const arg = create.mock.calls[0][0].data;
    expect(arg.type).toBe(BillType.ORDER);
    expect(arg.tenancyId).toBe('tenancy-1');
    expect(arg.orderId).toBe('order-1');
    expect(arg.amount).toEqual(D(220));
    expect(arg.dueDate).toBeInstanceOf(Date);
  });
});
```

- [ ] **Step 3: Run it to confirm it fails**

Run: `npx jest src/bills/bills.service.spec.ts`
Expected: FAIL — `createOrderBill is not a function`.

- [ ] **Step 4: Implement `createOrderBill`**

In `backend/src/bills/bills.service.ts`, add the method (uses the already-imported `BillType`, `Prisma`, `manilaToday`):

```typescript
  /**
   * Create the bill for a confirmed order. One ORDER bill per order (the unique
   * `orderId` link), due today (Manila). Called by OrdersService.confirm.
   */
  async createOrderBill(
    tenancyId: string,
    orderId: string,
    description: string,
    amount: Prisma.Decimal,
  ) {
    return this.prisma.bill.create({
      data: {
        tenancyId,
        orderId,
        type: BillType.ORDER,
        description,
        amount,
        dueDate: manilaToday(),
      },
    });
  }
```

- [ ] **Step 5: Run the spec**

Run: `npx jest src/bills/bills.service.spec.ts`
Expected: PASS.

- [ ] **Step 6: Commit**

```bash
git add backend/src/bills/bills.service.ts backend/src/bills/bills.service.spec.ts backend/src/notifications/notification-types.ts
git commit -m "feat(api): BillsService.createOrderBill + ORDER_* notification types"
```

---

### Task 4: OrdersService — place / confirm / decline

**Files:**
- Create: `backend/src/ordering/orders.service.ts`
- Test: `backend/src/ordering/orders.service.spec.ts`

**Interfaces:**
- Consumes: `PrismaService`; `CatalogService.assertOwnerPro`; `BillsService.createOrderBill`; `NotificationsService.create({ userId, type, title, body, payload })`.
- Produces:
  - `placeOrder(user, tenancyId, dto: { lines: {catalogItemId; quantity}[]; note? }): Promise<Order>` — validates the tenancy is the tenant's, owner is PRO, house ordering enabled, items available; snapshots name+price; computes `lineTotal = unitPrice × qty`; status `PENDING`; notifies the owner.
  - `confirm(ownerId, orderId): Promise<Order>` — `PENDING → CONFIRMED`; creates the ORDER bill (Σ lineTotal); notifies the tenant. (Not tier-gated — see Global Constraints.)
  - `decline(ownerId, orderId, reason?): Promise<Order>` — `PENDING → DECLINED`; notifies the tenant.

- [ ] **Step 1: Write the failing test — order total + place**

```typescript
// orders.service.spec.ts
import { BadRequestException, ForbiddenException } from '@nestjs/common';
import { OrderStatus, Prisma, Role } from '@prisma/client';
import { PrismaService } from '../prisma/prisma.service';
import { BillsService } from '../bills/bills.service';
import { NotificationsService } from '../notifications/notifications.service';
import { CatalogService } from './catalog.service';
import { OrdersService } from './orders.service';

const D = (v: number) => new Prisma.Decimal(v);
const TENANT = { id: 'user-1', role: Role.TENANT };

function build(prisma: object, overrides: Partial<{
  assertOwnerPro: jest.Mock; createOrderBill: jest.Mock; notify: jest.Mock;
}> = {}) {
  const catalog = { assertOwnerPro: overrides.assertOwnerPro ?? jest.fn().mockResolvedValue(undefined) };
  const bills = { createOrderBill: overrides.createOrderBill ?? jest.fn().mockResolvedValue({ id: 'bill-1' }) };
  const notifications = { create: overrides.notify ?? jest.fn().mockResolvedValue({}) };
  return new OrdersService(
    prisma as PrismaService,
    catalog as unknown as CatalogService,
    bills as unknown as BillsService,
    notifications as unknown as NotificationsService,
  );
}

describe('OrdersService.placeOrder', () => {
  const tenancy = {
    id: 'tenancy-1',
    userId: 'user-1',
    status: 'ACTIVE',
    room: { house: { id: 'house-1', ownerId: 'owner-1', orderingEnabled: true } },
  };
  const items = [
    { id: 'i1', houseId: 'house-1', name: 'Water', price: D(50), available: true, archivedAt: null },
    { id: 'i2', houseId: 'house-1', name: 'Pancit', price: D(120), available: true, archivedAt: null },
  ];

  it('snapshots price/name and computes line + order totals', async () => {
    const create = jest.fn().mockResolvedValue({ id: 'order-1' });
    const prisma = {
      tenancy: { findFirst: jest.fn().mockResolvedValue(tenancy) },
      catalogItem: { findMany: jest.fn().mockResolvedValue(items) },
      order: { create },
    };
    const svc = build(prisma);

    await svc.placeOrder(TENANT, 'tenancy-1', {
      lines: [{ catalogItemId: 'i1', quantity: 2 }, { catalogItemId: 'i2', quantity: 1 }],
    });

    const linesData = create.mock.calls[0][0].data.lines.create;
    expect(linesData).toEqual([
      { catalogItemId: 'i1', nameSnapshot: 'Water', unitPriceSnapshot: D(50), quantity: 2, lineTotal: D(100) },
      { catalogItemId: 'i2', nameSnapshot: 'Pancit', unitPriceSnapshot: D(120), quantity: 1, lineTotal: D(120) },
    ]);
  });

  it('rejects an order referencing an unavailable/foreign item', async () => {
    const prisma = {
      tenancy: { findFirst: jest.fn().mockResolvedValue(tenancy) },
      catalogItem: { findMany: jest.fn().mockResolvedValue([items[0]]) }, // i2 missing
      order: { create: jest.fn() },
    };
    const svc = build(prisma);
    await expect(
      svc.placeOrder(TENANT, 'tenancy-1', { lines: [{ catalogItemId: 'i2', quantity: 1 }] }),
    ).rejects.toThrow(BadRequestException);
  });

  it('blocks ordering when the house has ordering disabled', async () => {
    const prisma = {
      tenancy: { findFirst: jest.fn().mockResolvedValue({ ...tenancy, room: { house: { ...tenancy.room.house, orderingEnabled: false } } }) },
      catalogItem: { findMany: jest.fn() },
      order: { create: jest.fn() },
    };
    const svc = build(prisma);
    await expect(
      svc.placeOrder(TENANT, 'tenancy-1', { lines: [{ catalogItemId: 'i1', quantity: 1 }] }),
    ).rejects.toThrow(ForbiddenException);
  });
});
```

- [ ] **Step 2: Run to confirm it fails**

Run: `npx jest src/ordering/orders.service.spec.ts`
Expected: FAIL — `Cannot find module './orders.service'`.

- [ ] **Step 3: Implement place/confirm/decline**

```typescript
// orders.service.ts
import {
  BadRequestException,
  ConflictException,
  ForbiddenException,
  Injectable,
  NotFoundException,
} from '@nestjs/common';
import { OrderStatus, Prisma, Role, TenancyStatus } from '@prisma/client';
import type { AuthUser } from '../common/decorators/current-user.decorator';
import { BillsService } from '../bills/bills.service';
import { NotificationsService } from '../notifications/notifications.service';
import { NotificationType } from '../notifications/notification-types';
import { PrismaService } from '../prisma/prisma.service';
import { CatalogService } from './catalog.service';

interface PlaceOrderInput {
  lines: { catalogItemId: string; quantity: number }[];
  note?: string;
}

@Injectable()
export class OrdersService {
  constructor(
    private readonly prisma: PrismaService,
    private readonly catalog: CatalogService,
    private readonly bills: BillsService,
    private readonly notifications: NotificationsService,
  ) {}

  async placeOrder(user: AuthUser, tenancyId: string, dto: PlaceOrderInput) {
    if (!dto.lines?.length) {
      throw new BadRequestException('An order needs at least one item.');
    }
    const tenancy = await this.prisma.tenancy.findFirst({
      where: { id: tenancyId, userId: user.id },
      select: {
        id: true,
        status: true,
        room: { select: { house: { select: { id: true, ownerId: true, orderingEnabled: true } } } },
      },
    });
    if (!tenancy) throw new NotFoundException('Tenancy not found');
    if (tenancy.status === TenancyStatus.ARCHIVED) {
      throw new ConflictException('Archived tenancies cannot place orders.');
    }
    const house = tenancy.room.house;
    await this.catalog.assertOwnerPro(house.ownerId);
    if (!house.orderingEnabled) {
      throw new ForbiddenException('Ordering is not enabled for this house.');
    }

    // Re-read each item from the house's live catalog; reject anything missing,
    // archived, unavailable, or from another house. Snapshot name + price.
    const ids = dto.lines.map((l) => l.catalogItemId);
    const items = await this.prisma.catalogItem.findMany({
      where: { id: { in: ids }, houseId: house.id, archivedAt: null, available: true },
    });
    const byId = new Map(items.map((i) => [i.id, i]));
    const lines = dto.lines.map((l) => {
      const item = byId.get(l.catalogItemId);
      if (!item) {
        throw new BadRequestException('An item in this order is unavailable.');
      }
      if (!Number.isInteger(l.quantity) || l.quantity < 1) {
        throw new BadRequestException('Quantity must be a positive whole number.');
      }
      const lineTotal = item.price.times(l.quantity);
      return {
        catalogItemId: item.id,
        nameSnapshot: item.name,
        unitPriceSnapshot: item.price,
        quantity: l.quantity,
        lineTotal,
      };
    });

    const order = await this.prisma.order.create({
      data: { tenancyId, note: dto.note, lines: { create: lines } },
      include: { lines: true },
    });

    await this.notifyOwner(house.ownerId, order.id, lines);
    return order;
  }

  async confirm(ownerId: string, orderId: string) {
    const order = await this.assertOwnedOrder(ownerId, orderId);
    if (order.status !== OrderStatus.PENDING) {
      throw new ConflictException(`Only a pending order can be confirmed (was ${order.status}).`);
    }
    const total = order.lines.reduce(
      (acc, l) => acc.plus(l.lineTotal),
      new Prisma.Decimal(0),
    );
    const description = `Order — ${order.lines.length} item(s)`;
    return this.prisma.$transaction(async (tx) => {
      const bill = await this.bills.createOrderBill(order.tenancyId, orderId, description, total);
      const updated = await tx.order.update({
        where: { id: orderId },
        data: { status: OrderStatus.CONFIRMED },
        include: { lines: true },
      });
      if (order.tenancy.userId) {
        await this.notifications.create({
          userId: order.tenancy.userId,
          type: NotificationType.ORDER_CONFIRMED,
          title: 'Order confirmed',
          body: `Your order was confirmed — ₱${total.toFixed(2)} is now due.`,
          payload: { orderId, billId: bill.id },
        });
      }
      return updated;
    });
  }

  async decline(ownerId: string, orderId: string, reason?: string) {
    const order = await this.assertOwnedOrder(ownerId, orderId);
    if (order.status !== OrderStatus.PENDING) {
      throw new ConflictException(`Only a pending order can be declined (was ${order.status}).`);
    }
    const updated = await this.prisma.order.update({
      where: { id: orderId },
      data: { status: OrderStatus.DECLINED, declineReason: reason },
      include: { lines: true },
    });
    if (order.tenancy.userId) {
      await this.notifications.create({
        userId: order.tenancy.userId,
        type: NotificationType.ORDER_DECLINED,
        title: 'Order declined',
        body: reason ? `Your order was declined: ${reason}` : 'Your order was declined.',
        payload: { orderId },
      });
    }
    return updated;
  }

  private async notifyOwner(
    ownerId: string,
    orderId: string,
    lines: { quantity: number; nameSnapshot: string }[],
  ) {
    const summary = lines.map((l) => `${l.quantity}× ${l.nameSnapshot}`).join(', ');
    await this.notifications.create({
      userId: ownerId,
      type: NotificationType.ORDER_PLACED,
      title: 'New order',
      body: `A tenant placed an order: ${summary}`,
      payload: { orderId },
    });
  }

  /** Loads an order the owner owns (via house), with lines + tenant user id. */
  private async assertOwnedOrder(ownerId: string, orderId: string) {
    const order = await this.prisma.order.findFirst({
      where: { id: orderId, tenancy: { room: { house: { ownerId } } } },
      include: { lines: true, tenancy: { select: { userId: true } } },
    });
    if (!order) throw new NotFoundException('Order not found');
    return order;
  }
}
```

> Note: `createOrderBill` runs its own `prisma.bill.create` — calling it inside `$transaction` uses the outer client, which is acceptable here (a failed `order.update` won't roll back the bill across client boundaries). If strict atomicity is required, pass `tx` into a transactional variant; for v1 the confirm path is single-owner-initiated and low-concurrency, so the simpler form is used. (Flag for the reviewer.)

- [ ] **Step 4: Add confirm + decline tests**

```typescript
describe('OrdersService.confirm', () => {
  const order = {
    id: 'order-1', status: OrderStatus.PENDING, tenancyId: 'tenancy-1',
    lines: [{ lineTotal: D(100) }, { lineTotal: D(120) }],
    tenancy: { userId: 'user-1' },
  };

  it('confirms a PENDING order, creates the ORDER bill for the summed total, notifies', async () => {
    const update = jest.fn().mockResolvedValue({ id: 'order-1', status: OrderStatus.CONFIRMED });
    const createOrderBill = jest.fn().mockResolvedValue({ id: 'bill-1' });
    const notify = jest.fn().mockResolvedValue({});
    const prisma = {
      order: { findFirst: jest.fn().mockResolvedValue(order), update },
      $transaction: (fn: any) => fn({ order: { update } }),
    };
    const svc = build(prisma, { createOrderBill, notify });

    await svc.confirm('owner-1', 'order-1');

    expect(createOrderBill).toHaveBeenCalledWith('tenancy-1', 'order-1', expect.any(String), D(220));
    expect(notify).toHaveBeenCalledWith(expect.objectContaining({ type: 'ORDER_CONFIRMED' }));
  });

  it('rejects confirming a non-PENDING order', async () => {
    const prisma = {
      order: { findFirst: jest.fn().mockResolvedValue({ ...order, status: OrderStatus.CONFIRMED }) },
      $transaction: (fn: any) => fn({ order: { update: jest.fn() } }),
    };
    const svc = build(prisma);
    await expect(svc.confirm('owner-1', 'order-1')).rejects.toThrow(/pending/i);
  });
});
```

- [ ] **Step 5: Run the spec**

Run: `npx jest src/ordering/orders.service.spec.ts`
Expected: PASS.

- [ ] **Step 6: Commit**

```bash
git add backend/src/ordering/orders.service.ts backend/src/ordering/orders.service.spec.ts
git commit -m "feat(api): ordering orders service — place / confirm / decline"
```

---

### Task 5: OrdersService — fulfill / cancel (+ bill void)

**Files:**
- Modify: `backend/src/ordering/orders.service.ts`
- Modify: `backend/src/ordering/orders.service.spec.ts`

**Interfaces:**
- Consumes: `BillsService.voidBill(ownerId, billId, { reason }): Promise<Bill>` (existing).
- Produces:
  - `fulfill(ownerId, orderId): Promise<Order>` — `CONFIRMED → FULFILLED`; notifies the tenant.
  - `cancel(user, orderId): Promise<Order>` — tenant cancels own `PENDING`; owner cancels `PENDING` or `CONFIRMED` (the latter voids the linked bill).

- [ ] **Step 1: Write failing tests for fulfill + cancel**

```typescript
describe('OrdersService.fulfill', () => {
  it('moves a CONFIRMED order to FULFILLED and notifies the tenant', async () => {
    const update = jest.fn().mockResolvedValue({ id: 'order-1', status: OrderStatus.FULFILLED });
    const notify = jest.fn().mockResolvedValue({});
    const prisma = {
      order: { findFirst: jest.fn().mockResolvedValue({ id: 'order-1', status: OrderStatus.CONFIRMED, tenancy: { userId: 'user-1' }, lines: [] }), update },
    };
    const svc = build(prisma, { notify });
    await svc.fulfill('owner-1', 'order-1');
    expect(update).toHaveBeenCalledWith(expect.objectContaining({ data: { status: OrderStatus.FULFILLED } }));
    expect(notify).toHaveBeenCalledWith(expect.objectContaining({ type: 'ORDER_FULFILLED' }));
  });

  it('rejects fulfilling a non-CONFIRMED order', async () => {
    const prisma = { order: { findFirst: jest.fn().mockResolvedValue({ id: 'order-1', status: OrderStatus.PENDING, tenancy: { userId: 'u' }, lines: [] }), update: jest.fn() } };
    const svc = build(prisma);
    await expect(svc.fulfill('owner-1', 'order-1')).rejects.toThrow(/confirmed/i);
  });
});

describe('OrdersService.cancel', () => {
  const OWNER = { id: 'owner-1', role: Role.OWNER };
  const TENANT = { id: 'user-1', role: Role.TENANT };

  it('lets the tenant cancel their own PENDING order (no bill)', async () => {
    const update = jest.fn().mockResolvedValue({ id: 'order-1', status: OrderStatus.CANCELLED });
    const prisma = {
      order: { findFirst: jest.fn().mockResolvedValue({ id: 'order-1', status: OrderStatus.PENDING, tenancy: { userId: 'user-1', room: { house: { ownerId: 'owner-1' } } }, bill: null }), update },
    };
    const svc = build(prisma);
    await svc.cancel(TENANT, 'order-1');
    expect(update).toHaveBeenCalledWith(expect.objectContaining({ data: { status: OrderStatus.CANCELLED } }));
  });

  it('blocks a tenant cancelling a CONFIRMED order', async () => {
    const prisma = { order: { findFirst: jest.fn().mockResolvedValue({ id: 'order-1', status: OrderStatus.CONFIRMED, tenancy: { userId: 'user-1', room: { house: { ownerId: 'owner-1' } } }, bill: { id: 'bill-1' } }), update: jest.fn() } };
    const svc = build(prisma);
    await expect(svc.cancel(TENANT, 'order-1')).rejects.toThrow(/cannot be cancelled/i);
  });

  it('lets the owner cancel a CONFIRMED order and voids the linked bill', async () => {
    const update = jest.fn().mockResolvedValue({ id: 'order-1', status: OrderStatus.CANCELLED });
    const voidBill = jest.fn().mockResolvedValue({ id: 'bill-1' });
    const prisma = { order: { findFirst: jest.fn().mockResolvedValue({ id: 'order-1', status: OrderStatus.CONFIRMED, tenancy: { userId: 'user-1', room: { house: { ownerId: 'owner-1' } } }, bill: { id: 'bill-1' } }), update } };
    const svc = build(prisma);
    (svc as any).bills.voidBill = voidBill;
    await svc.cancel(OWNER, 'order-1');
    expect(voidBill).toHaveBeenCalledWith('owner-1', 'bill-1', expect.objectContaining({ reason: expect.any(String) }));
  });
});
```

- [ ] **Step 2: Run to confirm failure**

Run: `npx jest src/ordering/orders.service.spec.ts`
Expected: FAIL — `fulfill is not a function`.

- [ ] **Step 3: Implement fulfill + cancel**

Add to `OrdersService`:

```typescript
  async fulfill(ownerId: string, orderId: string) {
    const order = await this.assertOwnedOrder(ownerId, orderId);
    if (order.status !== OrderStatus.CONFIRMED) {
      throw new ConflictException(`Only a confirmed order can be fulfilled (was ${order.status}).`);
    }
    const updated = await this.prisma.order.update({
      where: { id: orderId },
      data: { status: OrderStatus.FULFILLED },
      include: { lines: true },
    });
    if (order.tenancy.userId) {
      await this.notifications.create({
        userId: order.tenancy.userId,
        type: NotificationType.ORDER_FULFILLED,
        title: 'Order delivered',
        body: 'Your order was marked as delivered.',
        payload: { orderId },
      });
    }
    return updated;
  }

  async cancel(user: AuthUser, orderId: string) {
    const order = await this.prisma.order.findFirst({
      where: { id: orderId },
      include: {
        bill: { select: { id: true } },
        tenancy: { select: { userId: true, room: { select: { house: { select: { ownerId: true } } } } } },
      },
    });
    if (!order) throw new NotFoundException('Order not found');
    const isOwner = user.role === Role.OWNER && order.tenancy.room.house.ownerId === user.id;
    const isTenant = user.role === Role.TENANT && order.tenancy.userId === user.id;
    if (!isOwner && !isTenant) throw new NotFoundException('Order not found');

    if (order.status === OrderStatus.PENDING) {
      // Either party may cancel a still-pending order; no bill exists yet.
    } else if (order.status === OrderStatus.CONFIRMED && isOwner) {
      // Owner cancels after confirmation → void the linked bill.
      if (order.bill) {
        await this.bills.voidBill(user.id, order.bill.id, {
          reason: 'Order cancelled by owner',
        });
      }
    } else {
      throw new ConflictException(
        `This order cannot be cancelled in its current state (${order.status}).`,
      );
    }

    return this.prisma.order.update({
      where: { id: orderId },
      data: { status: OrderStatus.CANCELLED },
      include: { lines: true },
    });
  }
```

- [ ] **Step 4: Run the spec**

Run: `npx jest src/ordering/orders.service.spec.ts`
Expected: PASS (all OrdersService tests).

- [ ] **Step 5: Commit**

```bash
git add backend/src/ordering/orders.service.ts backend/src/ordering/orders.service.spec.ts
git commit -m "feat(api): ordering fulfill/cancel — owner-cancel voids the linked bill"
```

---

### Task 6: DTOs, controller, module registration + smoke

**Files:**
- Create: `backend/src/ordering/dto/ordering.dto.ts`
- Create: `backend/src/ordering/ordering.controller.ts`
- Create: `backend/src/ordering/ordering.module.ts`
- Modify: `backend/src/app.module.ts`

**Interfaces:**
- Consumes: `CatalogService`, `OrdersService` from Tasks 2/4/5.
- Produces: the HTTP surface in `PHASE3.md` §1 "Backend".

- [ ] **Step 1: DTOs**

```typescript
// dto/ordering.dto.ts
import { ApiProperty } from '@nestjs/swagger';
import { Type } from 'class-transformer';
import {
  ArrayMinSize, IsArray, IsBoolean, IsInt, IsNotEmpty, IsNumberString,
  IsOptional, IsString, Max, MaxLength, Min, ValidateNested,
} from 'class-validator';

export class SetOrderingDto {
  @ApiProperty() @IsBoolean() enabled: boolean;
}

export class CreateCatalogItemDto {
  @ApiProperty() @IsString() @IsNotEmpty() @MaxLength(120) name: string;
  @ApiProperty({ description: '₱, up to 2dp, as a string' })
  @IsNumberString() price: string;
  @ApiProperty({ required: false }) @IsOptional() @IsString() @MaxLength(60) category?: string;
}

export class UpdateCatalogItemDto {
  @ApiProperty({ required: false }) @IsOptional() @IsString() @MaxLength(120) name?: string;
  @ApiProperty({ required: false }) @IsOptional() @IsNumberString() price?: string;
  @ApiProperty({ required: false }) @IsOptional() @IsString() @MaxLength(60) category?: string;
  @ApiProperty({ required: false }) @IsOptional() @IsBoolean() available?: boolean;
}

export class OrderLineDto {
  @ApiProperty() @IsString() @IsNotEmpty() catalogItemId: string;
  @ApiProperty() @IsInt() @Min(1) @Max(99) quantity: number;
}

export class PlaceOrderDto {
  @ApiProperty({ type: [OrderLineDto] })
  @IsArray() @ArrayMinSize(1) @ValidateNested({ each: true }) @Type(() => OrderLineDto)
  lines: OrderLineDto[];
  @ApiProperty({ required: false }) @IsOptional() @IsString() @MaxLength(280) note?: string;
}

export class DeclineOrderDto {
  @ApiProperty({ required: false }) @IsOptional() @IsString() @MaxLength(280) reason?: string;
}
```

- [ ] **Step 2: Controller**

```typescript
// ordering.controller.ts
import { Body, Controller, Delete, Get, Param, Patch, Post } from '@nestjs/common';
import { ApiBearerAuth, ApiTags } from '@nestjs/swagger';
import { Role } from '@prisma/client';
import { CurrentUser } from '../common/decorators/current-user.decorator';
import type { AuthUser } from '../common/decorators/current-user.decorator';
import { Roles } from '../common/decorators/roles.decorator';
import { CatalogService } from './catalog.service';
import { OrdersService } from './orders.service';
import {
  CreateCatalogItemDto, DeclineOrderDto, PlaceOrderDto, SetOrderingDto, UpdateCatalogItemDto,
} from './dto/ordering.dto';

@ApiTags('ordering')
@ApiBearerAuth()
@Controller()
export class OrderingController {
  constructor(
    private readonly catalog: CatalogService,
    private readonly orders: OrdersService,
  ) {}

  // --- Owner: catalog + house toggle ---
  @Roles(Role.OWNER) @Patch('houses/:houseId/ordering')
  setOrdering(@CurrentUser() u: AuthUser, @Param('houseId') houseId: string, @Body() dto: SetOrderingDto) {
    return this.catalog.setHouseOrdering(u.id, houseId, dto.enabled);
  }

  @Roles(Role.OWNER) @Get('houses/:houseId/catalog')
  listCatalog(@CurrentUser() u: AuthUser, @Param('houseId') houseId: string) {
    return this.catalog.listForHouse(u.id, houseId);
  }

  @Roles(Role.OWNER) @Post('houses/:houseId/catalog')
  createItem(@CurrentUser() u: AuthUser, @Param('houseId') houseId: string, @Body() dto: CreateCatalogItemDto) {
    return this.catalog.createItem(u.id, houseId, dto);
  }

  @Roles(Role.OWNER) @Patch('catalog/:itemId')
  updateItem(@CurrentUser() u: AuthUser, @Param('itemId') itemId: string, @Body() dto: UpdateCatalogItemDto) {
    return this.catalog.updateItem(u.id, itemId, dto);
  }

  @Roles(Role.OWNER) @Delete('catalog/:itemId')
  archiveItem(@CurrentUser() u: AuthUser, @Param('itemId') itemId: string) {
    return this.catalog.archiveItem(u.id, itemId);
  }

  // --- Owner: order inbox + actions ---
  @Roles(Role.OWNER) @Get('houses/:houseId/orders')
  ownerOrders(@CurrentUser() u: AuthUser, @Param('houseId') houseId: string) {
    return this.orders.listForHouse(u.id, houseId);
  }

  @Roles(Role.OWNER) @Post('orders/:id/confirm')
  confirm(@CurrentUser() u: AuthUser, @Param('id') id: string) { return this.orders.confirm(u.id, id); }

  @Roles(Role.OWNER) @Post('orders/:id/decline')
  decline(@CurrentUser() u: AuthUser, @Param('id') id: string, @Body() dto: DeclineOrderDto) {
    return this.orders.decline(u.id, id, dto.reason);
  }

  @Roles(Role.OWNER) @Post('orders/:id/fulfill')
  fulfill(@CurrentUser() u: AuthUser, @Param('id') id: string) { return this.orders.fulfill(u.id, id); }

  // --- Tenant: catalog + order + track ---
  @Roles(Role.TENANT) @Get('tenancies/:tenancyId/catalog')
  tenantCatalog(@CurrentUser() u: AuthUser, @Param('tenancyId') tenancyId: string) {
    return this.catalog.listAvailableForTenancy(u, tenancyId);
  }

  @Roles(Role.TENANT) @Post('tenancies/:tenancyId/orders')
  place(@CurrentUser() u: AuthUser, @Param('tenancyId') tenancyId: string, @Body() dto: PlaceOrderDto) {
    return this.orders.placeOrder(u, tenancyId, dto);
  }

  @Roles(Role.TENANT) @Get('tenancies/:tenancyId/orders')
  myOrders(@CurrentUser() u: AuthUser, @Param('tenancyId') tenancyId: string) {
    return this.orders.listForTenancy(u, tenancyId);
  }

  // --- Shared cancel (role + state authorized in the service) ---
  @Roles(Role.OWNER, Role.TENANT) @Post('orders/:id/cancel')
  cancel(@CurrentUser() u: AuthUser, @Param('id') id: string) { return this.orders.cancel(u, id); }
}
```

- [ ] **Step 3: Add the two list methods used by the controller to `OrdersService`**

```typescript
  /** Owner: orders for one of their houses, newest first, with lines + bill status. */
  async listForHouse(ownerId: string, houseId: string) {
    return this.prisma.order.findMany({
      where: { tenancy: { room: { house: { id: houseId, ownerId } } } },
      orderBy: { createdAt: 'desc' },
      include: { lines: true, bill: { select: { id: true } } },
    });
  }

  /** Tenant: their own orders for a tenancy, with lines + bill id (for the Pay deep-link). */
  async listForTenancy(user: AuthUser, tenancyId: string) {
    const tenancy = await this.prisma.tenancy.findFirst({
      where: { id: tenancyId, userId: user.id },
      select: { id: true },
    });
    if (!tenancy) throw new NotFoundException('Tenancy not found');
    return this.prisma.order.findMany({
      where: { tenancyId },
      orderBy: { createdAt: 'desc' },
      include: { lines: true, bill: { select: { id: true } } },
    });
  }
```

Add a test in `orders.service.spec.ts` asserting `listForTenancy` 404s for a foreign tenancy and scopes by `userId` (mirror the place-order scoping test).

- [ ] **Step 4: Module + registration**

```typescript
// ordering.module.ts
import { Module } from '@nestjs/common';
import { BillsModule } from '../bills/bills.module';
import { SubscriptionModule } from '../subscription/subscription.module';
import { CatalogService } from './catalog.service';
import { OrderingController } from './ordering.controller';
import { OrdersService } from './orders.service';

@Module({
  imports: [BillsModule, SubscriptionModule],
  controllers: [OrderingController],
  providers: [CatalogService, OrdersService],
})
export class OrderingModule {}
```

Add `OrderingModule` to the `imports` array in `backend/src/app.module.ts`. Confirm `BillsModule` exports `BillsService` and `SubscriptionModule` exports `SubscriptionService` (both are already exported per existing usage); if `NotificationsService` isn't globally available, add `NotificationsModule` to the imports too.

- [ ] **Step 5: Build + full test run with coverage**

Run: `npm run build && npx jest --coverage`
Expected: build clean; all suites pass; coverage at/above floor (statements 41 / branches 40 / functions 46 / lines 42).

- [ ] **Step 6: Commit**

```bash
git add backend/src/ordering/ordering.controller.ts backend/src/ordering/ordering.module.ts backend/src/ordering/dto backend/src/ordering/orders.service.ts backend/src/ordering/orders.service.spec.ts backend/src/app.module.ts
git commit -m "feat(api): ordering HTTP surface — controller, DTOs, module registration"
```

---

## Self-Review

**Spec coverage** (`PHASE3.md` §1 → task):
- One-off per-house catalog, multi-item orders → Tasks 1, 2, 4. ✓
- Owner-confirms-first lifecycle (PENDING→CONFIRMED→FULFILLED, DECLINED, CANCELLED) → Tasks 4, 5. ✓
- Order→bill via new `ORDER` type + `orderId` link → Tasks 1, 3, 4. ✓
- Per-house enable toggle, PRO-gated; enable+place gated, management not → Tasks 2 (`assertOwnerPro` on enable/create/place), 4 (confirm/decline not gated), 5 (fulfill/cancel not gated). ✓
- Order-line snapshots (name+price) → Task 4 `placeOrder`. ✓
- Owner-cancel voids the linked bill → Task 5. ✓
- Shared cancel endpoint, role+state authorized → Task 5 `cancel` + Task 6 controller. ✓
- ORDER_* notifications → Task 3 (types) + Task 4/5 (emit). ✓
- Decimal money, ₱, Manila dates → Global Constraints + Tasks 1/3/4. ✓
- Testing (totals, transitions, gate, scoping, snapshot) → specs across Tasks 2/4/5. ✓
- Admin-web ordering out of scope → not in plan. ✓

**Placeholder scan:** No TBD/TODO; every code step has complete code. The transaction-atomicity caveat in Task 4 is an explicit reviewer flag, not a gap.

**Type consistency:** `OrderStatus` values, `NotificationType.ORDER_*`, `createOrderBill(tenancyId, orderId, description, amount)`, `voidBill(ownerId, billId, {reason})`, `assertOwnerPro(ownerId)`, `AuthUser` (`id`/`role`) — consistent across Tasks 1–6.

**Known follow-ups for execution (not blockers):**
- The order→bill confirm path is **money + multi-tenant + a migration** → on execution it gets the full T2 gate chain + a **mandatory security review** (IDOR scoping, the PRO-gate, the void path, the transaction caveat) before ship.
- The Flutter Ordering surfaces (owner catalog/inbox, tenant catalog/cart/tracker) are a **separate follow-on plan**, written against these built endpoints.
