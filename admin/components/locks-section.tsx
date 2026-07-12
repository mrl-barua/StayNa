"use client";

import * as React from "react";
import { Lock, LockOpen, ShieldAlert } from "lucide-react";
import { toast } from "sonner";
import { Badge } from "@/components/ui/badge";
import { Button } from "@/components/ui/button";
import { Card } from "@/components/ui/card";
import { Skeleton } from "@/components/ui/skeleton";
import {
  Table,
  TableBody,
  TableCell,
  TableHead,
  TableHeader,
  TableRow,
} from "@/components/ui/table";
import { ConfirmDialog } from "@/components/confirm-dialog";
import { clientFetch } from "@/lib/client-fetch";
import { TIER_LABEL } from "@/lib/tiers";
import type {
  LockOverCapSummary,
  OwnerLocks,
} from "@/lib/types";

/** null cap = unlimited. */
function capLabel(cap: number | null): string {
  return cap === null ? "unlimited" : String(cap);
}

function summaryMessage(s: LockOverCapSummary): string {
  const lockedHouses = s.lockedHouseIds.length;
  const lockedRooms = s.lockedRoomIds.length;
  const skipped = s.skippedOccupiedHouseIds.length + s.skippedOccupiedRoomIds.length;
  if (lockedHouses === 0 && lockedRooms === 0 && skipped === 0) {
    return "Nothing was over the plan's cap — no action needed.";
  }
  const parts: string[] = [];
  if (lockedHouses > 0 || lockedRooms > 0) {
    parts.push(
      `Locked ${lockedHouses} house${lockedHouses === 1 ? "" : "s"} and ${lockedRooms} room${lockedRooms === 1 ? "" : "s"}.`,
    );
  }
  if (skipped > 0) {
    parts.push(
      `Skipped ${skipped} occupied unit${skipped === 1 ? "" : "s"} still over cap — move tenants out first.`,
    );
  }
  return parts.join(" ");
}

type EntityConfirm = {
  kind: "house" | "room";
  id: string;
  name: string;
  action: "lock" | "unlock";
};

/**
 * Owner-detail "Locks & caps" section: tier caps vs current usage, a
 * confirm-gated bulk "Lock all over-cap" action, and per-house/per-room
 * lock/unlock tables. Mirrors the payments-summary section's loading/error/
 * empty-state conventions.
 */
export function LocksSection({ ownerId }: { ownerId: string }) {
  const [locks, setLocks] = React.useState<OwnerLocks | null>(null);
  const [error, setError] = React.useState<string | null>(null);
  const [confirmBulk, setConfirmBulk] = React.useState(false);
  const [entityConfirm, setEntityConfirm] = React.useState<EntityConfirm | null>(
    null,
  );

  const load = React.useCallback(async () => {
    setError(null);
    const res = await clientFetch<OwnerLocks>(
      `/api/owners/${ownerId}/locks`,
      undefined,
      "Failed to load locks.",
    );
    if (!res.ok) {
      setError(res.message);
      return;
    }
    setLocks(res.data);
  }, [ownerId]);

  React.useEffect(() => {
    void load();
  }, [load]);

  async function lockAllOverCap() {
    const res = await clientFetch<LockOverCapSummary>(
      `/api/owners/${ownerId}/lock-over-cap`,
      { method: "POST" },
      "Could not lock over-cap units.",
    );
    if (!res.ok) {
      toast.error(res.message);
      return;
    }
    toast.success(summaryMessage(res.data));
    await load();
  }

  async function toggleEntity(c: EntityConfirm) {
    const path = c.kind === "house" ? "houses" : "rooms";
    const res = await clientFetch(
      `/api/${path}/${c.id}/${c.action}`,
      { method: "POST" },
      `Could not ${c.action} the ${c.kind}.`,
    );
    if (!res.ok) {
      toast.error(res.message);
      return;
    }
    toast.success(
      `${c.name} ${c.action === "lock" ? "locked" : "unlocked"}.`,
    );
    await load();
  }

  const houseNameById = React.useMemo(
    () => new Map((locks?.houses ?? []).map((h) => [h.id, h.name])),
    [locks],
  );

  return (
    <div className="space-y-3">
      <div className="flex flex-wrap items-center justify-between gap-2">
        <h2 className="text-sm font-medium text-muted-foreground">
          Locks &amp; caps
        </h2>
        {locks && (
          <Button
            variant="outline"
            size="sm"
            disabled={!locks.overCap}
            onClick={() => setConfirmBulk(true)}
          >
            <Lock className="h-3.5 w-3.5" />
            Lock all over-cap
          </Button>
        )}
      </div>

      {error ? (
        <Card className="flex flex-col items-center gap-3 py-12 text-center">
          <p className="text-sm text-muted-foreground">{error}</p>
          <Button variant="outline" size="sm" onClick={() => void load()}>
            Try again
          </Button>
        </Card>
      ) : locks === null ? (
        <Card className="space-y-3 p-5">
          <Skeleton className="h-5 w-64" />
          <Skeleton className="h-20 w-full" />
        </Card>
      ) : (
        <>
          <Card className="flex flex-wrap items-center gap-x-6 gap-y-2 p-4 text-sm">
            <span className="font-medium">{TIER_LABEL[locks.tier]} plan</span>
            <span className="text-muted-foreground">
              Houses {locks.usage.activeHouses}/{capLabel(locks.caps.houseCap)}{" "}
              active
              {locks.usage.totalHouses !== locks.usage.activeHouses &&
                ` (${locks.usage.totalHouses} total)`}
            </span>
            <span className="text-muted-foreground">
              Rooms per house cap: {capLabel(locks.caps.roomCap)}
            </span>
            {locks.overCap ? (
              <Badge variant="destructive">
                <ShieldAlert className="h-3 w-3" />
                Over cap
              </Badge>
            ) : (
              <Badge variant="success">Within cap</Badge>
            )}
          </Card>

          {locks.houses.length === 0 ? (
            <Card className="py-12 text-center text-sm text-muted-foreground">
              This owner has no boarding houses yet.
            </Card>
          ) : (
            <>
              <LockTable
                title="Houses"
                columns={["Name", "Rooms", "Occupancy", "Status", ""]}
                rows={locks.houses.map((h) => (
                  <TableRow key={h.id}>
                    <TableCell className="font-medium">
                      {h.name}
                      {h.overCapRooms && (
                        <Badge variant="destructive" className="ml-2">
                          Rooms over cap
                        </Badge>
                      )}
                    </TableCell>
                    <TableCell className="text-muted-foreground">
                      {h.activeRoomCount}/{capLabel(locks.caps.roomCap)} active
                      {h.roomCount !== h.activeRoomCount &&
                        ` (${h.roomCount} total)`}
                    </TableCell>
                    <TableCell>
                      <OccupancyBadge occupied={h.occupied} />
                    </TableCell>
                    <TableCell>
                      <LockedBadge locked={h.locked} />
                    </TableCell>
                    <TableCell>
                      <ToggleButton
                        locked={h.locked}
                        disabled={!h.locked && h.occupied}
                        disabledTitle="Occupied houses cannot be locked."
                        onClick={() =>
                          setEntityConfirm({
                            kind: "house",
                            id: h.id,
                            name: h.name,
                            action: h.locked ? "unlock" : "lock",
                          })
                        }
                      />
                    </TableCell>
                  </TableRow>
                ))}
              />

              <LockTable
                title="Rooms"
                columns={["Name", "House", "Occupancy", "Status", ""]}
                rows={locks.rooms.map((r) => (
                  <TableRow key={r.id}>
                    <TableCell className="font-medium">{r.name}</TableCell>
                    <TableCell className="text-muted-foreground">
                      {houseNameById.get(r.houseId) ?? "—"}
                    </TableCell>
                    <TableCell>
                      <OccupancyBadge occupied={r.occupied} />
                    </TableCell>
                    <TableCell>
                      <LockedBadge locked={r.locked} />
                    </TableCell>
                    <TableCell>
                      <ToggleButton
                        locked={r.locked}
                        disabled={!r.locked && r.occupied}
                        disabledTitle="Occupied rooms cannot be locked."
                        onClick={() =>
                          setEntityConfirm({
                            kind: "room",
                            id: r.id,
                            name: r.name,
                            action: r.locked ? "unlock" : "lock",
                          })
                        }
                      />
                    </TableCell>
                  </TableRow>
                ))}
              />
            </>
          )}
        </>
      )}

      <ConfirmDialog
        open={confirmBulk}
        onOpenChange={setConfirmBulk}
        title="Lock all over-cap units?"
        description="Every vacant house or room past this owner's current plan limit gets locked. Occupied units are always skipped and left for the owner to resolve."
        confirmLabel="Lock over-cap units"
        onConfirm={lockAllOverCap}
      />
      <ConfirmDialog
        open={entityConfirm !== null}
        onOpenChange={(o) => !o && setEntityConfirm(null)}
        title={
          entityConfirm
            ? `${entityConfirm.action === "lock" ? "Lock" : "Unlock"} ${entityConfirm.name}?`
            : ""
        }
        description={
          entityConfirm?.action === "lock"
            ? "Locking removes this unit from the owner's active count against their plan cap."
            : "Unlocking is blocked if it would push the owner over their plan's cap."
        }
        confirmLabel={entityConfirm?.action === "lock" ? "Lock" : "Unlock"}
        destructive={entityConfirm?.action === "lock"}
        onConfirm={async () => {
          if (entityConfirm) await toggleEntity(entityConfirm);
        }}
      />
    </div>
  );
}

function OccupancyBadge({ occupied }: { occupied: boolean }) {
  return occupied ? (
    <Badge variant="default">Occupied</Badge>
  ) : (
    <Badge variant="outline">Vacant</Badge>
  );
}

function LockedBadge({ locked }: { locked: boolean }) {
  return locked ? (
    <Badge variant="destructive">
      <Lock className="h-3 w-3" />
      Locked
    </Badge>
  ) : (
    <Badge variant="success">
      <LockOpen className="h-3 w-3" />
      Active
    </Badge>
  );
}

function ToggleButton({
  locked,
  disabled,
  disabledTitle,
  onClick,
}: {
  locked: boolean;
  disabled: boolean;
  disabledTitle: string;
  onClick: () => void;
}) {
  return (
    <Button
      variant="outline"
      size="sm"
      disabled={disabled}
      title={disabled ? disabledTitle : undefined}
      onClick={onClick}
    >
      {locked ? "Unlock" : "Lock"}
    </Button>
  );
}

function LockTable({
  title,
  columns,
  rows,
}: {
  title: string;
  columns: string[];
  rows: React.ReactNode[];
}) {
  return (
    <Card className="overflow-hidden">
      <div className="border-b bg-muted/40 px-4 py-2 text-xs font-medium uppercase tracking-wide text-muted-foreground">
        {title}
      </div>
      <Table>
        <TableHeader>
          <TableRow>
            {columns.map((c, i) => (
              <TableHead key={i} className={i === columns.length - 1 ? "w-24" : undefined}>
                {c}
              </TableHead>
            ))}
          </TableRow>
        </TableHeader>
        <TableBody>{rows}</TableBody>
      </Table>
    </Card>
  );
}
