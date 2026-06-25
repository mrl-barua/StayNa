# Over-cap self-service — lock/unlock active units (Phase 3.3)

Date: 2026-06-25 · Status: approved · Canonical spec: [`PHASE3.md` §4](../../../PHASE3.md)

This is the brainstorming companion to `PHASE3.md` §4 (the canonical, detailed spec). It records the grilled decisions and the design at a glance. Read §4 for the full backend/Flutter/testing detail.

## Problem (A3)

The launch upsell promises *"lock others to stay within the cap,"* but `lockedAt` on `BoardingHouse`/`Room` has been **read-only** since launch — there is no endpoint to set/clear it and no toggle UI. Everything *around* the mutation already exists:

- Schema: `BoardingHouse.lockedAt`, `Room.lockedAt` (both `DateTime?`).
- Enforcement: `assertCanAddHouse`/`assertCanAddRoom` count only unlocked (and unarchived) items; `assertHouseUnlocked`/`assertRoomUnlocked` block writes on locked items (a locked house freezes its rooms).
- Read-side: `getOwnerSubscription` returns `overCap` + per-house `locked`/`activeRooms`.

This increment fills the single gap — the lock/unlock mutation — plus the inline UI and honest copy. **No schema change.**

## Grilled decisions

1. **Voluntary toggle** — over-cap stays tolerated (caps block only *adds*); owner voluntarily locks/unlocks. No forced gate.
2. **Houses + rooms** — both levels get a toggle; a locked house cascades to freeze its rooms.
3. **Locked = vacant only** — reject locking a unit with a live tenancy (`ACTIVE`/`INVITED`); house blocked if any room is occupied → `409`.
4. **Cap-gated unlock** — unlock only if active count stays ≤ cap (reuse `canAddWithinCap`); a room can't be unlocked under a locked house → `403`.
5. **Inline on the subscription dashboard** — expandable house rows + room sub-rows, each with a toggle; occupied units show a disabled toggle + "Occupied" marker.
6. **Add-ons** — honest over-cap upsell copy. (E2 `options.last` crash: **grounding correction — already fixed** in `request_upgrade_screen.dart`; no work needed.)

## Design at a glance

- **Backend** (`subscription/` module, no new module): 4 endpoints — `POST /subscription/{houses|rooms}/:id/{lock|unlock}` — each `@Roles(OWNER)`, ownership-checked (404 on non-owner), returning the refreshed subscription snapshot. New `SubscriptionService` methods enforce the lock/unlock rules above. `getOwnerSubscription` payload extended additively with per-house `occupied` + `rooms: [{ id, name, locked, occupied }]`.
- **Flutter** (`subscription/` feature): `HouseUsage` gains `occupied` + `rooms`; new `RoomUsage`; repository lock/unlock methods that invalidate `subscriptionProvider`; the USAGE list becomes interactive; honest upsell copy; E2 guard.
- **Testing**: backend service spec covers every guard (409 occupied, 403 over-cap unlock, 403 room-under-locked-house, 404 non-owner) + happy paths; Flutter data-layer repo + model tests. Backend coverage floor (41/40/46/42) held. Screens not widget-tested (app convention).

## Out of scope

Forced/blocking reconciliation · auto-lock on downgrade · warn-and-allow locking of occupied units · bulk "lock all over-cap" · admin-side lock management · payment gateway / self-signup · KYC · any schema change.
