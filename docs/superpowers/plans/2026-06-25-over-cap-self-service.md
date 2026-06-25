# Over-cap Self-Service (lock/unlock active units) Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Let an over-cap owner self-select which boarding houses/rooms stay active and lock the rest — fulfilling the launch upsell promise ("lock others to stay within the cap") that has been read-only since launch (A3).

**Architecture:** The schema (`BoardingHouse.lockedAt`, `Room.lockedAt`), cap enforcement, write-guards, and the read-side already exist. This plan adds only the missing **lock/unlock mutation** (4 `POST` endpoints on the existing `subscription` module), extends the `getOwnerSubscription` payload with per-house `occupied` + `rooms`, and makes the Flutter subscription-dashboard USAGE list interactive. No schema change, no new module, no new dependencies.

**Tech Stack:** NestJS + Prisma + Postgres (backend), Jest. Flutter + Riverpod (codegen) + Dio (app), `flutter_test`.

**Canonical spec:** [`PHASE3.md` §4](../../../PHASE3.md). **Design doc:** [`docs/superpowers/specs/2026-06-25-over-cap-self-service-design.md`](../specs/2026-06-25-over-cap-self-service-design.md).

**Grounding notes (verified against current code):**
- The house model is **`BoardingHouse`** (`prisma.boardingHouse.*`); the relation field on `Room` is `house`.
- "Active tenancy" / occupied = a `Tenancy` with `status IN (ACTIVE, INVITED)` (`ARCHIVED` = moved out, does not count).
- App package is **`boarding_house`**; uses **riverpod codegen** (`@riverpod` + `part '*.g.dart'`; generated files are committed; regenerate with `dart run build_runner build`).
- **Every Flutter implementer MUST run FULL-app `flutter analyze`** (a scoped analyze previously missed a non-exhaustive switch).
- **E2 (`request_upgrade_screen.dart` `options.last` crash) is already fixed** — line 76 guards the empty list and `build()` (line 123) guards the empty branch. No E2 work in this plan.
- `apiErrorMessage(Object)` lives in `lib/core/api/api_client.dart` (extracts a server message from a `DioException`).
- Backend coverage floor: **41/40/46/42** (statements/branch/func/line) — must hold.

---

## File Structure

**Backend** (`backend/src/subscription/`)
- Modify `subscription.service.ts` — extend `getOwnerSubscription` (add `occupied` + `rooms`); add `lockHouse`/`unlockHouse`/`lockRoom`/`unlockRoom`.
- Modify `subscription.controller.ts` — add 4 `POST` endpoints.
- Modify `subscription.service.spec.ts` — update the `getOwnerSubscription` mocks/assertions; add lock/unlock specs.

**Flutter** (`app/lib/features/subscription/`)
- Modify `domain/models.dart` — new `RoomUsage`; extend `HouseUsage` with `occupied` + `rooms`.
- Modify `data/subscription_repository.dart` — 4 lock/unlock methods.
- Modify `presentation/dashboard_screen.dart` — interactive expandable house/room rows with toggles + honest upsell copy.
- Create `app/test/features/subscription/subscription_repository_test.dart` — model-parse + repo lock/unlock tests.

---

## Task 1: Extend `getOwnerSubscription` payload (occupied + rooms)

**Files:**
- Modify: `backend/src/subscription/subscription.service.ts` (the `getOwnerSubscription` method, ~lines 100-140)
- Test: `backend/src/subscription/subscription.service.spec.ts` (the `getOwnerSubscription` describe block, ~lines 213-266)

- [ ] **Step 1: Update the existing `getOwnerSubscription` test mocks + assertions to the new shape**

Replace the entire `describe('SubscriptionService.getOwnerSubscription()', ...)` block (lines 213-266) with:

```ts
describe('SubscriptionService.getOwnerSubscription()', () => {
  it('reports caps, active usage, per-room state, and occupancy', async () => {
    const prisma = {
      user: {
        findUniqueOrThrow: jest
          .fn()
          .mockResolvedValue({ tier: Tier.FREE, tierPaidThru: null }),
      },
      boardingHouse: {
        findMany: jest.fn().mockResolvedValue([
          {
            id: 'h1',
            name: 'A',
            lockedAt: null,
            rooms: [
              { id: 'r1', name: '101', lockedAt: null, tenancies: [{ id: 't1' }] },
              { id: 'r2', name: '102', lockedAt: null, tenancies: [] },
            ],
          },
          {
            id: 'h2',
            name: 'B',
            lockedAt: new Date(),
            rooms: [{ id: 'r3', name: '201', lockedAt: null, tenancies: [] }],
          },
        ]),
      },
    };
    const svc = await buildService(prisma);
    const result = await svc.getOwnerSubscription(OWNER_ID);

    expect(result.tier).toBe(Tier.FREE);
    expect(result.caps).toEqual({ houseCap: 1, roomCap: 5 });
    expect(result.usage.activeHouses).toBe(1); // h2 is locked
    expect(result.usage.totalHouses).toBe(2);
    expect(result.usage.houses[0]).toEqual({
      id: 'h1',
      name: 'A',
      locked: false,
      occupied: true, // r1 has a live tenancy
      activeRooms: 2,
      rooms: [
        { id: 'r1', name: '101', locked: false, occupied: true },
        { id: 'r2', name: '102', locked: false, occupied: false },
      ],
    });
    expect(result.usage.houses[1].occupied).toBe(false);
    expect(result.overCap).toBe(false);

    // The rooms query must fetch all non-archived rooms (locked + unlocked)
    // with a live-tenancy probe.
    const arg = prisma.boardingHouse.findMany.mock.calls[0][0];
    expect(arg.select.rooms.where).toEqual({ archivedAt: null });
    expect(arg.select.rooms.select.tenancies.where).toEqual({
      status: { in: [TenancyStatus.ACTIVE, TenancyStatus.INVITED] },
    });
  });

  it('flags overCap when an active house exceeds the room cap', async () => {
    const prisma = {
      user: {
        findUniqueOrThrow: jest
          .fn()
          .mockResolvedValue({ tier: Tier.FREE, tierPaidThru: null }),
      },
      boardingHouse: {
        findMany: jest.fn().mockResolvedValue([
          {
            id: 'h1',
            name: 'A',
            lockedAt: null,
            rooms: Array.from({ length: 6 }, (_, i) => ({
              id: `r${i}`,
              name: `${i}`,
              lockedAt: null,
              tenancies: [],
            })),
          },
        ]),
      },
    };
    const svc = await buildService(prisma);
    const result = await svc.getOwnerSubscription(OWNER_ID);
    expect(result.overCap).toBe(true); // 6 active rooms > FREE roomCap of 5
  });

  it('a locked room does not count toward activeRooms', async () => {
    const prisma = {
      user: {
        findUniqueOrThrow: jest
          .fn()
          .mockResolvedValue({ tier: Tier.FREE, tierPaidThru: null }),
      },
      boardingHouse: {
        findMany: jest.fn().mockResolvedValue([
          {
            id: 'h1',
            name: 'A',
            lockedAt: null,
            rooms: [
              { id: 'r1', name: '101', lockedAt: null, tenancies: [] },
              { id: 'r2', name: '102', lockedAt: new Date(), tenancies: [] },
            ],
          },
        ]),
      },
    };
    const svc = await buildService(prisma);
    const result = await svc.getOwnerSubscription(OWNER_ID);
    expect(result.usage.houses[0].activeRooms).toBe(1); // r2 locked
    expect(result.usage.houses[0].rooms[1].locked).toBe(true);
  });
});
```

Add `TenancyStatus` to the `@prisma/client` import at the top of the spec file:

```ts
import { Tier, TenancyStatus } from '@prisma/client';
```

- [ ] **Step 2: Run the test to verify it fails**

Run: `cd backend && npx jest subscription.service --silent`
Expected: FAIL — `getOwnerSubscription` doesn't return `occupied`/`rooms` yet; the new `toEqual` and query-shape assertions fail.

- [ ] **Step 3: Rewrite `getOwnerSubscription` to the new shape**

In `subscription.service.ts`, add `TenancyStatus` to the `@prisma/client` import:

```ts
import { Role, Tier, TenancyStatus, UpgradeRequestStatus } from '@prisma/client';
```

Replace the body of `getOwnerSubscription` (lines ~100-140) with:

```ts
  async getOwnerSubscription(ownerId: string) {
    const owner = await this.prisma.user.findUniqueOrThrow({
      where: { id: ownerId },
      select: { tier: true, tierPaidThru: true },
    });
    const houses = await this.prisma.boardingHouse.findMany({
      where: { ownerId },
      orderBy: { createdAt: 'asc' },
      select: {
        id: true,
        name: true,
        lockedAt: true,
        rooms: {
          where: { archivedAt: null },
          orderBy: { name: 'asc' },
          select: {
            id: true,
            name: true,
            lockedAt: true,
            tenancies: {
              where: {
                status: { in: [TenancyStatus.ACTIVE, TenancyStatus.INVITED] },
              },
              select: { id: true },
              take: 1,
            },
          },
        },
      },
    });

    const caps = tierCaps(owner.tier);
    const houseUsage = houses.map((h) => {
      const rooms = h.rooms.map((r) => ({
        id: r.id,
        name: r.name,
        locked: r.lockedAt !== null,
        occupied: r.tenancies.length > 0,
      }));
      const activeRooms = rooms.filter((r) => !r.locked).length;
      return {
        id: h.id,
        name: h.name,
        locked: h.lockedAt !== null,
        occupied: rooms.some((r) => r.occupied),
        activeRooms,
        rooms,
      };
    });
    const activeHouses = houseUsage.filter((h) => !h.locked).length;
    const overCap =
      isOverCap(activeHouses, caps.houseCap) ||
      houseUsage.some(
        (h) => !h.locked && isOverCap(h.activeRooms, caps.roomCap),
      );

    return {
      tier: owner.tier,
      tierPaidThru: owner.tierPaidThru,
      caps,
      usage: { activeHouses, totalHouses: houses.length, houses: houseUsage },
      overCap,
    };
  }
```

- [ ] **Step 4: Run the test to verify it passes**

Run: `cd backend && npx jest subscription.service --silent`
Expected: PASS (all `getOwnerSubscription` tests green).

- [ ] **Step 5: Commit**

```bash
git add backend/src/subscription/subscription.service.ts backend/src/subscription/subscription.service.spec.ts
git commit -m "feat(api): subscription payload exposes per-room lock state + occupancy"
```

---

## Task 2: House lock/unlock service methods

**Files:**
- Modify: `backend/src/subscription/subscription.service.ts`
- Test: `backend/src/subscription/subscription.service.spec.ts`

- [ ] **Step 1: Write the failing tests**

Append a new describe block to `subscription.service.spec.ts` (after the `getOwnerSubscription` block). It needs `NotFoundException`/`ConflictException` — extend the `@nestjs/common` import at the top:

```ts
import {
  BadRequestException,
  ConflictException,
  ForbiddenException,
  NotFoundException,
} from '@nestjs/common';
```

```ts
// ---------------------------------------------------------------------------
// lockHouse / unlockHouse
// ---------------------------------------------------------------------------
describe('SubscriptionService house lock/unlock', () => {
  // Minimal snapshot stub so the methods can return getOwnerSubscription().
  function snapshotStubs() {
    return {
      user: {
        findUniqueOrThrow: jest
          .fn()
          .mockResolvedValue({ tier: Tier.FREE, tierPaidThru: null }),
      },
    };
  }

  it('lockHouse: vacant house → sets lockedAt and returns the snapshot', async () => {
    const update = jest.fn().mockResolvedValue({});
    const prisma = {
      ...snapshotStubs(),
      boardingHouse: {
        findFirst: jest.fn().mockResolvedValue({ id: HOUSE_ID, rooms: [] }),
        update,
        findMany: jest.fn().mockResolvedValue([]),
      },
    };
    const svc = await buildService(prisma);
    const result = await svc.lockHouse(OWNER_ID, HOUSE_ID);

    expect(prisma.boardingHouse.findFirst).toHaveBeenCalledWith({
      where: { id: HOUSE_ID, ownerId: OWNER_ID },
      select: expect.objectContaining({ id: true, lockedAt: true }),
    });
    expect(update).toHaveBeenCalledWith({
      where: { id: HOUSE_ID },
      data: { lockedAt: expect.any(Date) },
    });
    expect(result.tier).toBe(Tier.FREE);
  });

  it('lockHouse: occupied house → ConflictException, no update', async () => {
    const update = jest.fn();
    const prisma = {
      boardingHouse: {
        findFirst: jest
          .fn()
          .mockResolvedValue({ id: HOUSE_ID, rooms: [{ id: 'r1' }] }),
        update,
      },
    };
    const svc = await buildService(prisma);
    await expect(svc.lockHouse(OWNER_ID, HOUSE_ID)).rejects.toThrow(
      ConflictException,
    );
    expect(update).not.toHaveBeenCalled();
  });

  it('lockHouse: not the owner → NotFoundException', async () => {
    const prisma = {
      boardingHouse: { findFirst: jest.fn().mockResolvedValue(null), update: jest.fn() },
    };
    const svc = await buildService(prisma);
    await expect(svc.lockHouse(OWNER_ID, HOUSE_ID)).rejects.toThrow(
      NotFoundException,
    );
  });

  it('unlockHouse: within cap → clears lockedAt', async () => {
    const update = jest.fn().mockResolvedValue({});
    const prisma = {
      ...snapshotStubs(),
      boardingHouse: {
        findFirst: jest
          .fn()
          .mockResolvedValue({ id: HOUSE_ID, lockedAt: new Date() }),
        count: jest.fn().mockResolvedValue(0), // 0 active → cap 1 has room
        update,
        findMany: jest.fn().mockResolvedValue([]),
      },
    };
    const svc = await buildService(prisma);
    await svc.unlockHouse(OWNER_ID, HOUSE_ID);
    expect(update).toHaveBeenCalledWith({
      where: { id: HOUSE_ID },
      data: { lockedAt: null },
    });
  });

  it('unlockHouse: would exceed cap → ForbiddenException, no update', async () => {
    const update = jest.fn();
    const prisma = {
      user: { findUniqueOrThrow: jest.fn().mockResolvedValue({ tier: Tier.FREE }) },
      boardingHouse: {
        findFirst: jest
          .fn()
          .mockResolvedValue({ id: HOUSE_ID, lockedAt: new Date() }),
        count: jest.fn().mockResolvedValue(1), // already 1 active, FREE cap = 1
        update,
      },
    };
    const svc = await buildService(prisma);
    await expect(svc.unlockHouse(OWNER_ID, HOUSE_ID)).rejects.toThrow(
      ForbiddenException,
    );
    expect(update).not.toHaveBeenCalled();
  });

  it('unlockHouse: already unlocked → no-op, no cap check', async () => {
    const count = jest.fn();
    const update = jest.fn();
    const prisma = {
      ...snapshotStubs(),
      boardingHouse: {
        findFirst: jest
          .fn()
          .mockResolvedValue({ id: HOUSE_ID, lockedAt: null }),
        count,
        update,
        findMany: jest.fn().mockResolvedValue([]),
      },
    };
    const svc = await buildService(prisma);
    await svc.unlockHouse(OWNER_ID, HOUSE_ID);
    expect(count).not.toHaveBeenCalled();
    expect(update).not.toHaveBeenCalled();
  });
});
```

- [ ] **Step 2: Run the tests to verify they fail**

Run: `cd backend && npx jest subscription.service --silent`
Expected: FAIL — `lockHouse`/`unlockHouse` are not defined.

- [ ] **Step 3: Implement the methods**

Add `ConflictException`, `NotFoundException` to the `@nestjs/common` import at the top of `subscription.service.ts`:

```ts
import {
  BadRequestException,
  ConflictException,
  ForbiddenException,
  Injectable,
  NotFoundException,
} from '@nestjs/common';
```

Add these two methods to `SubscriptionService` (place them after `assertRoomUnlocked`, before `getOwnerSubscription`):

```ts
  /**
   * Owner self-service: lock a boarding house to drop it below the active cap.
   * Only a vacant house (no live tenancy in any room) may be locked, so a
   * locked house never strands a billed-but-frozen tenant.
   */
  async lockHouse(ownerId: string, houseId: string) {
    const house = await this.prisma.boardingHouse.findFirst({
      where: { id: houseId, ownerId },
      select: {
        id: true,
        lockedAt: true,
        rooms: {
          where: {
            archivedAt: null,
            tenancies: {
              some: {
                status: { in: [TenancyStatus.ACTIVE, TenancyStatus.INVITED] },
              },
            },
          },
          select: { id: true },
          take: 1,
        },
      },
    });
    if (!house) throw new NotFoundException('Boarding house not found.');
    if (house.rooms.length > 0) {
      throw new ConflictException(
        'This house has active tenants. Move them out first, or lock a different unit.',
      );
    }
    await this.prisma.boardingHouse.update({
      where: { id: houseId },
      data: { lockedAt: new Date() },
    });
    return this.getOwnerSubscription(ownerId);
  }

  /**
   * Owner self-service: unlock a house (reactivate it). Allowed only if the
   * active house count stays within the plan cap — unlock == "add an active
   * house back", so it reuses canAddWithinCap.
   */
  async unlockHouse(ownerId: string, houseId: string) {
    const house = await this.prisma.boardingHouse.findFirst({
      where: { id: houseId, ownerId },
      select: { id: true, lockedAt: true },
    });
    if (!house) throw new NotFoundException('Boarding house not found.');
    if (house.lockedAt === null) return this.getOwnerSubscription(ownerId);

    const tier = await this.ownerTier(ownerId);
    const activeHouses = await this.prisma.boardingHouse.count({
      where: { ownerId, lockedAt: null },
    });
    if (!canAddWithinCap(activeHouses, tierCaps(tier).houseCap)) {
      throw new ForbiddenException(
        'Unlocking this house would exceed your plan limit. Lock another house or upgrade your plan first.',
      );
    }
    await this.prisma.boardingHouse.update({
      where: { id: houseId },
      data: { lockedAt: null },
    });
    return this.getOwnerSubscription(ownerId);
  }
```

- [ ] **Step 4: Run the tests to verify they pass**

Run: `cd backend && npx jest subscription.service --silent`
Expected: PASS.

- [ ] **Step 5: Commit**

```bash
git add backend/src/subscription/subscription.service.ts backend/src/subscription/subscription.service.spec.ts
git commit -m "feat(api): lock/unlock boarding house (vacant-only lock, cap-gated unlock)"
```

---

## Task 3: Room lock/unlock service methods

**Files:**
- Modify: `backend/src/subscription/subscription.service.ts`
- Test: `backend/src/subscription/subscription.service.spec.ts`

- [ ] **Step 1: Write the failing tests**

Append to `subscription.service.spec.ts`:

```ts
// ---------------------------------------------------------------------------
// lockRoom / unlockRoom
// ---------------------------------------------------------------------------
describe('SubscriptionService room lock/unlock', () => {
  const ROOM_ID = 'room-uuid';

  it('lockRoom: vacant room → sets lockedAt', async () => {
    const update = jest.fn().mockResolvedValue({});
    const prisma = {
      user: { findUniqueOrThrow: jest.fn().mockResolvedValue({ tier: Tier.FREE, tierPaidThru: null }) },
      room: {
        findFirst: jest.fn().mockResolvedValue({ id: ROOM_ID, tenancies: [] }),
        update,
      },
      boardingHouse: { findMany: jest.fn().mockResolvedValue([]) },
    };
    const svc = await buildService(prisma);
    await svc.lockRoom(OWNER_ID, ROOM_ID);

    expect(prisma.room.findFirst).toHaveBeenCalledWith({
      where: { id: ROOM_ID, house: { ownerId: OWNER_ID } },
      select: expect.objectContaining({ id: true }),
    });
    expect(update).toHaveBeenCalledWith({
      where: { id: ROOM_ID },
      data: { lockedAt: expect.any(Date) },
    });
  });

  it('lockRoom: occupied room → ConflictException', async () => {
    const update = jest.fn();
    const prisma = {
      room: {
        findFirst: jest.fn().mockResolvedValue({ id: ROOM_ID, tenancies: [{ id: 't1' }] }),
        update,
      },
    };
    const svc = await buildService(prisma);
    await expect(svc.lockRoom(OWNER_ID, ROOM_ID)).rejects.toThrow(ConflictException);
    expect(update).not.toHaveBeenCalled();
  });

  it('lockRoom: not the owner → NotFoundException', async () => {
    const prisma = { room: { findFirst: jest.fn().mockResolvedValue(null), update: jest.fn() } };
    const svc = await buildService(prisma);
    await expect(svc.lockRoom(OWNER_ID, ROOM_ID)).rejects.toThrow(NotFoundException);
  });

  it('unlockRoom: within cap and house unlocked → clears lockedAt', async () => {
    const update = jest.fn().mockResolvedValue({});
    const prisma = {
      user: { findUniqueOrThrow: jest.fn().mockResolvedValue({ tier: Tier.FREE, tierPaidThru: null }) },
      room: {
        findFirst: jest.fn().mockResolvedValue({
          id: ROOM_ID, lockedAt: new Date(), houseId: HOUSE_ID,
          house: { lockedAt: null },
        }),
        count: jest.fn().mockResolvedValue(2), // 2 active rooms, FREE cap = 5
        update,
      },
      boardingHouse: { findMany: jest.fn().mockResolvedValue([]) },
    };
    const svc = await buildService(prisma);
    await svc.unlockRoom(OWNER_ID, ROOM_ID);
    expect(prisma.room.count).toHaveBeenCalledWith({
      where: { houseId: HOUSE_ID, archivedAt: null, lockedAt: null },
    });
    expect(update).toHaveBeenCalledWith({
      where: { id: ROOM_ID },
      data: { lockedAt: null },
    });
  });

  it('unlockRoom: parent house locked → ForbiddenException, no update', async () => {
    const update = jest.fn();
    const prisma = {
      room: {
        findFirst: jest.fn().mockResolvedValue({
          id: ROOM_ID, lockedAt: new Date(), houseId: HOUSE_ID,
          house: { lockedAt: new Date() },
        }),
        count: jest.fn(),
        update,
      },
    };
    const svc = await buildService(prisma);
    await expect(svc.unlockRoom(OWNER_ID, ROOM_ID)).rejects.toThrow(ForbiddenException);
    expect(update).not.toHaveBeenCalled();
  });

  it('unlockRoom: would exceed room cap → ForbiddenException', async () => {
    const update = jest.fn();
    const prisma = {
      user: { findUniqueOrThrow: jest.fn().mockResolvedValue({ tier: Tier.FREE }) },
      room: {
        findFirst: jest.fn().mockResolvedValue({
          id: ROOM_ID, lockedAt: new Date(), houseId: HOUSE_ID,
          house: { lockedAt: null },
        }),
        count: jest.fn().mockResolvedValue(5), // already 5 active, FREE cap = 5
        update,
      },
    };
    const svc = await buildService(prisma);
    await expect(svc.unlockRoom(OWNER_ID, ROOM_ID)).rejects.toThrow(ForbiddenException);
    expect(update).not.toHaveBeenCalled();
  });
});
```

- [ ] **Step 2: Run the tests to verify they fail**

Run: `cd backend && npx jest subscription.service --silent`
Expected: FAIL — `lockRoom`/`unlockRoom` not defined.

- [ ] **Step 3: Implement the methods**

Add to `SubscriptionService` (after `unlockHouse`):

```ts
  /**
   * Owner self-service: lock a room. Vacant-only, same rationale as lockHouse.
   */
  async lockRoom(ownerId: string, roomId: string) {
    const room = await this.prisma.room.findFirst({
      where: { id: roomId, house: { ownerId } },
      select: {
        id: true,
        tenancies: {
          where: {
            status: { in: [TenancyStatus.ACTIVE, TenancyStatus.INVITED] },
          },
          select: { id: true },
          take: 1,
        },
      },
    });
    if (!room) throw new NotFoundException('Room not found.');
    if (room.tenancies.length > 0) {
      throw new ConflictException(
        'This room has an active tenant. Move them out first, or lock a different unit.',
      );
    }
    await this.prisma.room.update({
      where: { id: roomId },
      data: { lockedAt: new Date() },
    });
    return this.getOwnerSubscription(ownerId);
  }

  /**
   * Owner self-service: unlock a room. Blocked while its parent house is locked
   * (unlock the house first); otherwise cap-gated by the per-house room cap.
   */
  async unlockRoom(ownerId: string, roomId: string) {
    const room = await this.prisma.room.findFirst({
      where: { id: roomId, house: { ownerId } },
      select: {
        id: true,
        lockedAt: true,
        houseId: true,
        house: { select: { lockedAt: true } },
      },
    });
    if (!room) throw new NotFoundException('Room not found.');
    if (room.lockedAt === null) return this.getOwnerSubscription(ownerId);
    if (room.house.lockedAt !== null) {
      throw new ForbiddenException(
        "This room's house is locked. Unlock the house first.",
      );
    }

    const tier = await this.ownerTier(ownerId);
    const activeRooms = await this.prisma.room.count({
      where: { houseId: room.houseId, archivedAt: null, lockedAt: null },
    });
    if (!canAddWithinCap(activeRooms, tierCaps(tier).roomCap)) {
      throw new ForbiddenException(
        'Unlocking this room would exceed your plan limit. Lock another room or upgrade your plan first.',
      );
    }
    await this.prisma.room.update({
      where: { id: roomId },
      data: { lockedAt: null },
    });
    return this.getOwnerSubscription(ownerId);
  }
```

- [ ] **Step 4: Run the tests to verify they pass**

Run: `cd backend && npx jest subscription.service --silent`
Expected: PASS.

- [ ] **Step 5: Commit**

```bash
git add backend/src/subscription/subscription.service.ts backend/src/subscription/subscription.service.spec.ts
git commit -m "feat(api): lock/unlock room (vacant-only lock, cap-gated unlock, house-lock guard)"
```

---

## Task 4: Controller endpoints

**Files:**
- Modify: `backend/src/subscription/subscription.controller.ts`

(No new controller test — the controller is a thin passthrough, matching the existing `mine`/`requestUpgrade` handlers which have no controller test. The full backend suite is the gate.)

- [ ] **Step 1: Add the four endpoints**

Replace `subscription.controller.ts` with:

```ts
import { Body, Controller, Get, Param, Post } from '@nestjs/common';
import { ApiBearerAuth, ApiOperation, ApiTags } from '@nestjs/swagger';
import { Role } from '@prisma/client';
import { CurrentUser } from '../common/decorators/current-user.decorator';
import type { AuthUser } from '../common/decorators/current-user.decorator';
import { Roles } from '../common/decorators/roles.decorator';
import { RequestUpgradeDto } from './dto/subscription.dto';
import { SubscriptionService } from './subscription.service';

@ApiTags('subscription')
@ApiBearerAuth()
@Roles(Role.OWNER)
@Controller('subscription')
export class SubscriptionController {
  constructor(private readonly subscription: SubscriptionService) {}

  @Get()
  @ApiOperation({ summary: 'My current tier, caps, and usage (for the upsell)' })
  mine(@CurrentUser() user: AuthUser) {
    return this.subscription.getOwnerSubscription(user.id);
  }

  @Post('upgrade-request')
  @ApiOperation({ summary: 'Request a tier upgrade — notifies the admin' })
  requestUpgrade(
    @CurrentUser() user: AuthUser,
    @Body() dto: RequestUpgradeDto,
  ) {
    return this.subscription.requestUpgrade(user.id, dto);
  }

  @Post('houses/:houseId/lock')
  @ApiOperation({ summary: 'Lock a vacant house to stay within the plan cap' })
  lockHouse(@CurrentUser() user: AuthUser, @Param('houseId') houseId: string) {
    return this.subscription.lockHouse(user.id, houseId);
  }

  @Post('houses/:houseId/unlock')
  @ApiOperation({ summary: 'Unlock a house (cap-gated)' })
  unlockHouse(@CurrentUser() user: AuthUser, @Param('houseId') houseId: string) {
    return this.subscription.unlockHouse(user.id, houseId);
  }

  @Post('rooms/:roomId/lock')
  @ApiOperation({ summary: 'Lock a vacant room to stay within the plan cap' })
  lockRoom(@CurrentUser() user: AuthUser, @Param('roomId') roomId: string) {
    return this.subscription.lockRoom(user.id, roomId);
  }

  @Post('rooms/:roomId/unlock')
  @ApiOperation({ summary: 'Unlock a room (cap-gated, house must be unlocked)' })
  unlockRoom(@CurrentUser() user: AuthUser, @Param('roomId') roomId: string) {
    return this.subscription.unlockRoom(user.id, roomId);
  }
}
```

- [ ] **Step 2: Verify the full backend suite + lint**

Run: `cd backend && npm test`
Expected: PASS, coverage floor (41/40/46/42) held.

Run: `cd backend && npm run lint`
Expected: no errors.

- [ ] **Step 3: Commit**

```bash
git add backend/src/subscription/subscription.controller.ts
git commit -m "feat(api): POST /subscription/{houses,rooms}/:id/{lock,unlock} endpoints"
```

---

## Task 5: Flutter models — `RoomUsage` + extend `HouseUsage`

**Files:**
- Modify: `app/lib/features/subscription/domain/models.dart`
- Create: `app/test/features/subscription/subscription_repository_test.dart` (model-parse portion)

- [ ] **Step 1: Write the failing model-parse test**

Create `app/test/features/subscription/subscription_repository_test.dart`:

```dart
import 'package:flutter_test/flutter_test.dart';
import 'package:boarding_house/features/subscription/domain/models.dart';

void main() {
  group('Subscription.fromJson — rooms + occupancy', () {
    test('parses nested rooms, occupied flags, and locked state', () {
      final sub = Subscription.fromJson({
        'tier': 'FREE',
        'tierPaidThru': null,
        'caps': {'houseCap': 1, 'roomCap': 5},
        'overCap': true,
        'usage': {
          'activeHouses': 1,
          'totalHouses': 2,
          'houses': [
            {
              'id': 'h1',
              'name': 'Sunrise',
              'locked': false,
              'occupied': true,
              'activeRooms': 2,
              'rooms': [
                {'id': 'r1', 'name': '101', 'locked': false, 'occupied': true},
                {'id': 'r2', 'name': '102', 'locked': true, 'occupied': false},
              ],
            },
            {
              'id': 'h2',
              'name': 'Bayview',
              'locked': true,
              'occupied': false,
              'activeRooms': 0,
              'rooms': <Map<String, dynamic>>[],
            },
          ],
        },
      });

      final h1 = sub.usage.houses.first;
      expect(h1.occupied, true);
      expect(h1.rooms, hasLength(2));
      expect(h1.rooms[0].name, '101');
      expect(h1.rooms[0].occupied, true);
      expect(h1.rooms[1].locked, true);
      expect(sub.usage.houses[1].rooms, isEmpty);
      expect(sub.usage.houses[1].locked, true);
    });

    test('defaults occupied/rooms when fields are absent', () {
      final sub = Subscription.fromJson({
        'tier': 'FREE',
        'caps': {'houseCap': 1, 'roomCap': 5},
        'usage': {
          'houses': [
            {'id': 'h1', 'name': 'A', 'locked': false, 'activeRooms': 0},
          ],
        },
      });
      final h1 = sub.usage.houses.first;
      expect(h1.occupied, false);
      expect(h1.rooms, isEmpty);
    });
  });
}
```

- [ ] **Step 2: Run to verify it fails**

Run: `cd app && flutter test test/features/subscription/subscription_repository_test.dart`
Expected: FAIL — `HouseUsage` has no `occupied`/`rooms`; `RoomUsage` doesn't exist.

- [ ] **Step 3: Add `RoomUsage` and extend `HouseUsage`**

In `app/lib/features/subscription/domain/models.dart`, add a `RoomUsage` class above `HouseUsage`:

```dart
class RoomUsage {
  const RoomUsage({
    required this.id,
    required this.name,
    required this.locked,
    required this.occupied,
  });

  factory RoomUsage.fromJson(Map<String, dynamic> json) => RoomUsage(
        id: json['id'] as String,
        name: json['name'] as String,
        locked: json['locked'] as bool? ?? false,
        occupied: json['occupied'] as bool? ?? false,
      );

  final String id;
  final String name;
  final bool locked;
  final bool occupied;
}
```

Replace the `HouseUsage` class with:

```dart
class HouseUsage {
  const HouseUsage({
    required this.id,
    required this.name,
    required this.locked,
    required this.activeRooms,
    required this.occupied,
    required this.rooms,
  });

  factory HouseUsage.fromJson(Map<String, dynamic> json) => HouseUsage(
        id: json['id'] as String,
        name: json['name'] as String,
        locked: json['locked'] as bool? ?? false,
        activeRooms: (json['activeRooms'] ?? 0) as int,
        occupied: json['occupied'] as bool? ?? false,
        rooms: [
          for (final r in (json['rooms'] as List? ?? []))
            RoomUsage.fromJson(r as Map<String, dynamic>),
        ],
      );

  final String id;
  final String name;
  final bool locked;
  final int activeRooms;
  final bool occupied;
  final List<RoomUsage> rooms;
}
```

- [ ] **Step 4: Run to verify it passes**

Run: `cd app && flutter test test/features/subscription/subscription_repository_test.dart`
Expected: PASS.

- [ ] **Step 5: Commit**

```bash
git add app/lib/features/subscription/domain/models.dart app/test/features/subscription/subscription_repository_test.dart
git commit -m "feat(app): subscription models carry per-room lock state + occupancy"
```

---

## Task 6: Flutter repository — lock/unlock methods

**Files:**
- Modify: `app/lib/features/subscription/data/subscription_repository.dart`
- Test: `app/test/features/subscription/subscription_repository_test.dart` (add repo tests)

- [ ] **Step 1: Write the failing repo tests**

Add to the existing `subscription_repository_test.dart` (inside `main()`, a new group). Add these imports at the top of the file:

```dart
import 'package:boarding_house/features/subscription/data/subscription_repository.dart';
import '../../helpers/fake_adapter.dart';
```

```dart
  group('SubscriptionRepository lock/unlock', () {
    late FakeAdapter adapter;
    late SubscriptionRepository repo;

    // A minimal valid subscription snapshot the endpoints echo back.
    final snapshot = {
      'tier': 'FREE',
      'caps': {'houseCap': 1, 'roomCap': 5},
      'overCap': false,
      'usage': {'activeHouses': 0, 'totalHouses': 1, 'houses': []},
    };

    setUp(() {
      adapter = FakeAdapter();
      repo = SubscriptionRepository(dioWithAdapter(adapter));
    });

    test('lockHouse posts to the house lock path and parses the snapshot', () async {
      adapter.on('POST', '/subscription/houses/h1/lock', json: snapshot);
      final result = await repo.lockHouse('h1');
      expect(adapter.lastRequest.method, 'POST');
      expect(adapter.lastRequest.path, '/subscription/houses/h1/lock');
      expect(result.tier, Tier.free);
    });

    test('unlockHouse posts to the house unlock path', () async {
      adapter.on('POST', '/subscription/houses/h1/unlock', json: snapshot);
      await repo.unlockHouse('h1');
      expect(adapter.lastRequest.path, '/subscription/houses/h1/unlock');
    });

    test('lockRoom posts to the room lock path', () async {
      adapter.on('POST', '/subscription/rooms/r1/lock', json: snapshot);
      await repo.lockRoom('r1');
      expect(adapter.lastRequest.path, '/subscription/rooms/r1/lock');
    });

    test('unlockRoom posts to the room unlock path', () async {
      adapter.on('POST', '/subscription/rooms/r1/unlock', json: snapshot);
      await repo.unlockRoom('r1');
      expect(adapter.lastRequest.path, '/subscription/rooms/r1/unlock');
    });
  });
```

- [ ] **Step 2: Run to verify it fails**

Run: `cd app && flutter test test/features/subscription/subscription_repository_test.dart`
Expected: FAIL — `lockHouse`/etc. not defined on `SubscriptionRepository`.

- [ ] **Step 3: Add the methods**

In `app/lib/features/subscription/data/subscription_repository.dart`, add to the `SubscriptionRepository` class (after `requestUpgrade`):

```dart
  Future<Subscription> lockHouse(String houseId) =>
      _toggle('/subscription/houses/$houseId/lock');

  Future<Subscription> unlockHouse(String houseId) =>
      _toggle('/subscription/houses/$houseId/unlock');

  Future<Subscription> lockRoom(String roomId) =>
      _toggle('/subscription/rooms/$roomId/lock');

  Future<Subscription> unlockRoom(String roomId) =>
      _toggle('/subscription/rooms/$roomId/unlock');

  Future<Subscription> _toggle(String path) async {
    final response = await _dio.post(path);
    return Subscription.fromJson(response.data as Map<String, dynamic>);
  }
```

- [ ] **Step 4: Run to verify it passes**

Run: `cd app && flutter test test/features/subscription/subscription_repository_test.dart`
Expected: PASS.

- [ ] **Step 5: Commit**

```bash
git add app/lib/features/subscription/data/subscription_repository.dart app/test/features/subscription/subscription_repository_test.dart
git commit -m "feat(app): subscription repository lock/unlock house+room calls"
```

---

## Task 7: Flutter dashboard — interactive lock/unlock UI + honest copy

**Files:**
- Modify: `app/lib/features/subscription/presentation/dashboard_screen.dart`

(No widget test — screens are not widget-tested in this app, by convention. The gate is `flutter analyze` + the data-layer tests from Tasks 5-6.)

- [ ] **Step 1: Rewrite the upsell copy**

In `dashboard_screen.dart`, in `_UpsellCard.build`, replace the over-cap branch of the body `Text` (currently *"Some houses or rooms are locked because they exceed your … limits. Upgrade to unlock them."*) with honest copy:

```dart
            Text(
              overCap
                  ? "You're over your ${subscription.tier.label} limit. Lock "
                      'unused houses or rooms below to fit your plan, or '
                      'upgrade for more.'
                  : 'Upgrade for more boarding houses and rooms as you grow.',
              style: theme.textTheme.bodyMedium!
                  .copyWith(color: colors.textSecondary),
            ),
```

- [ ] **Step 2: Add the imports needed for toggling**

At the top of `dashboard_screen.dart`, add (alongside the existing imports):

```dart
import '../../../core/api/api_client.dart';
import '../data/subscription_repository.dart';
```

(`subscription_providers.dart` is already imported.)

- [ ] **Step 3: Replace `_HouseUsageRow` with an interactive, expandable Consumer widget**

Replace the entire `_HouseUsageRow` class (currently a `StatelessWidget`, ~lines 216-250) with:

```dart
/// One house in the USAGE list: name + lock/unlock toggle, expandable to its
/// rooms (each individually lock/unlock-able). Locking is vacant-only; the
/// server enforces the rules and returns the refreshed snapshot.
class _HouseUsageRow extends ConsumerStatefulWidget {
  const _HouseUsageRow({required this.house, required this.caps});

  final HouseUsage house;
  final TierCaps caps;

  @override
  ConsumerState<_HouseUsageRow> createState() => _HouseUsageRowState();
}

class _HouseUsageRowState extends ConsumerState<_HouseUsageRow> {
  bool _expanded = false;
  bool _busy = false;

  Future<void> _run(Future<Object?> Function() action) async {
    setState(() => _busy = true);
    try {
      await action();
      ref.invalidate(subscriptionProvider);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(apiErrorMessage(e))),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final house = widget.house;
    final repo = ref.read(subscriptionRepositoryProvider);
    final hasRooms = house.rooms.isNotEmpty;

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          InkWell(
            onTap: hasRooms ? () => setState(() => _expanded = !_expanded) : null,
            child: Row(
              children: [
                if (hasRooms)
                  Icon(
                    _expanded ? Icons.expand_less : Icons.expand_more,
                    size: 20,
                    color: colors.textSecondary,
                  ),
                Expanded(
                  child: Text(house.name,
                      style: Theme.of(context).textTheme.titleSmall),
                ),
                if (house.locked)
                  StatusBadge(label: 'Locked', color: colors.textSecondary),
                _LockToggle(
                  locked: house.locked,
                  occupied: house.occupied,
                  busy: _busy,
                  onLock: () => _run(() => repo.lockHouse(house.id)),
                  onUnlock: () => _run(() => repo.unlockHouse(house.id)),
                ),
              ],
            ),
          ),
          const SizedBox(height: 4),
          _MeterRow(
            label: 'Rooms',
            used: house.activeRooms,
            cap: widget.caps.roomCap,
          ),
          if (_expanded)
            for (final room in house.rooms)
              Padding(
                padding: const EdgeInsets.only(left: 20, top: 8),
                child: Row(
                  children: [
                    Expanded(
                      child: Text('Room ${room.name}',
                          style: Theme.of(context).textTheme.bodyMedium),
                    ),
                    if (room.locked)
                      StatusBadge(
                          label: 'Locked', color: colors.textSecondary),
                    // A room under a locked house is governed by the house lock.
                    _LockToggle(
                      locked: room.locked,
                      occupied: room.occupied,
                      busy: _busy,
                      disabled: house.locked,
                      onLock: () => _run(() => repo.lockRoom(room.id)),
                      onUnlock: () => _run(() => repo.unlockRoom(room.id)),
                    ),
                  ],
                ),
              ),
        ],
      ),
    );
  }
}

/// Lock/unlock affordance for a house or room. Shows an "Occupied" marker with
/// a disabled lock when the unit has a live tenant (vacant-only locking).
class _LockToggle extends StatelessWidget {
  const _LockToggle({
    required this.locked,
    required this.occupied,
    required this.busy,
    required this.onLock,
    required this.onUnlock,
    this.disabled = false,
  });

  final bool locked;
  final bool occupied;
  final bool busy;
  final bool disabled;
  final VoidCallback onLock;
  final VoidCallback onUnlock;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    // Occupied units can't be locked; an unlocked-but-occupied unit shows why.
    if (!locked && occupied) {
      return Padding(
        padding: const EdgeInsets.only(left: 8),
        child: Text('Occupied',
            style: Theme.of(context)
                .textTheme
                .labelSmall!
                .copyWith(color: colors.textSecondary)),
      );
    }
    final enabled = !busy && !disabled;
    return IconButton(
      visualDensity: VisualDensity.compact,
      tooltip: locked ? 'Unlock' : 'Lock',
      icon: Icon(
        locked ? Icons.lock_open_outlined : Icons.lock_outline,
        size: 20,
        color: enabled ? colors.accent : colors.textSecondary,
      ),
      onPressed: enabled ? (locked ? onUnlock : onLock) : null,
    );
  }
}
```

- [ ] **Step 4: Run the FULL-app analyzer**

Run: `cd app && flutter analyze`
Expected: "No issues found!" (Watch for non-exhaustive switches or unused imports — fix any before committing.)

- [ ] **Step 5: Run the app test suite**

Run: `cd app && flutter test`
Expected: PASS (all data-layer tests, including the new subscription tests).

- [ ] **Step 6: Commit**

```bash
git add app/lib/features/subscription/presentation/dashboard_screen.dart
git commit -m "feat(app): inline lock/unlock toggles + honest over-cap copy on dashboard"
```

---

## Final verification

- [ ] Backend: `cd backend && npm test && npm run lint` — green, coverage floor (41/40/46/42) held.
- [ ] App: `cd app && flutter analyze && flutter test` — clean, green.
- [ ] Manual device smoke (per `CLAUDE.md`: physical device, `adb reverse tcp:3001 tcp:3001`, `--dart-define=API_BASE_URL=http://127.0.0.1:3001`): as a FREE owner with 2+ houses, lock a vacant house → it drops out of the active count; try to lock an occupied unit → "Occupied" marker, no toggle; unlock past cap → blocked snackbar; verify the over-cap upsell copy reads honestly.

---

## Self-Review

**Spec coverage** (against `PHASE3.md` §4):
- Voluntary toggle, no blocking gate → Tasks 2/3/7 (toggles, no gate). ✓
- Houses + rooms, house-lock cascades → Tasks 2/3 (house + room methods); cascade is pre-existing (`assertRoomUnlocked`) and the UI disables room toggles under a locked house (Task 7). ✓
- Locked = vacant only (409) → `lockHouse`/`lockRoom` ConflictException (Tasks 2/3); UI "Occupied" marker (Task 7). ✓
- Cap-gated unlock (403); room can't unlock under locked house → `unlockHouse`/`unlockRoom` (Tasks 2/3). ✓
- Inline on dashboard, expandable, occupied indicator → Task 7. ✓
- `getOwnerSubscription` extended with `occupied` + `rooms` → Task 1. ✓
- IDOR (404 non-owner) → `findFirst` with `ownerId`/`house: { ownerId }` + NotFoundException (Tasks 2/3). ✓
- Endpoints return refreshed snapshot → all methods `return this.getOwnerSubscription(ownerId)`; controller passthrough (Task 4). ✓
- Honest upsell copy → Task 7 Step 1. ✓
- E2 → grounding correction (already fixed); no task, by design. ✓
- Testing: backend guards + happy paths (Tasks 1-3); Flutter model + repo tests (Tasks 5-6). ✓

**Placeholder scan:** none — every code step shows complete code.

**Type consistency:** `lockHouse/unlockHouse/lockRoom/unlockRoom(ownerId, id)` consistent across service (Tasks 2/3), controller (Task 4), repo `lockHouse/unlockHouse/lockRoom/unlockRoom(id)` (Task 6), and UI calls (Task 7). `RoomUsage{id,name,locked,occupied}` and `HouseUsage{...,occupied,rooms}` consistent across Task 1 (backend payload), Task 5 (model), Task 7 (UI consumption). `_LockToggle` params consistent between its two call sites.
