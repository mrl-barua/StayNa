"use client";

import * as React from "react";
import { Button } from "@/components/ui/button";
import { Card } from "@/components/ui/card";
import { Skeleton } from "@/components/ui/skeleton";
import { cn } from "@/lib/utils";
import type { PlatformStats } from "@/lib/types";

/* Number tile: label, one display-face number, a 13px note. Butter marks the
   tile that needs action; everything else sits on the surface. */
function StatCard({
  label,
  value,
  hint,
  needsAction = false,
}: {
  label: string;
  value: number | string;
  hint: string;
  needsAction?: boolean;
}) {
  return (
    <Card
      className={cn(
        "min-w-[9.5rem] flex-1 p-5",
        needsAction && "bg-butter text-butter-foreground",
      )}
    >
      <p className="text-sm font-medium">{label}</p>
      <p className="mt-2 font-display text-[44px] font-bold leading-[0.95] tracking-[-0.03em] tabular-nums">
        {value}
      </p>
      <p
        className={cn(
          "mt-2 text-[13px]",
          !needsAction && "text-muted-foreground",
        )}
      >
        {hint}
      </p>
    </Card>
  );
}

function TileSkeletons({ count }: { count: number }) {
  return (
    <>
      {Array.from({ length: count }).map((_, i) => (
        <Card key={i} className="min-w-[9.5rem] flex-1 p-5">
          <Skeleton className="h-4 w-20" />
          <Skeleton className="mt-3 h-10 w-12" />
          <Skeleton className="mt-3 h-3 w-24" />
        </Card>
      ))}
    </>
  );
}

/**
 * Account-wide KPIs. Figures are global (not page-scoped): `total` comes from
 * the paginated list's total, `overdue` from /admin/owners/overdue, and
 * `pendingUpgrades` from the upgrade-requests endpoint.
 */
export function StatCards({
  total,
  overdue,
  pendingUpgrades,
  stats,
  loading,
  error,
  upgradesError,
  onRetry,
}: {
  total: number | null;
  overdue: number | null;
  pendingUpgrades: number | null;
  /**
   * Platform-wide counters from /admin/stats. `undefined` = still loading
   * (skeleton row), `null` = unavailable (endpoint not deployed / failed —
   * the row is simply omitted and the classic three cards stand alone).
   */
  stats?: PlatformStats | null;
  loading: boolean;
  /** The owners request failed — show an explicit affordance, not skeletons. */
  error?: boolean;
  /** The upgrade-requests load failed — "0 pending" would be a lie. */
  upgradesError?: boolean;
  onRetry?: () => void;
}) {
  if (error && total === null) {
    return (
      <Card
        role="alert"
        className="flex flex-wrap items-center justify-between gap-3 p-5"
      >
        <p className="text-sm text-muted-foreground">
          Couldn&apos;t load the owner stats.
        </p>
        {onRetry && (
          <Button variant="outline" size="sm" onClick={onRetry}>
            Try again
          </Button>
        )}
      </Card>
    );
  }

  if (loading || total === null) {
    return (
      <div className="grid grid-cols-[repeat(auto-fill,minmax(9.5rem,1fr))] gap-3">
        <TileSkeletons count={3} />
      </div>
    );
  }

  const overdueCount = overdue ?? 0;
  const pending = pendingUpgrades ?? 0;

  return (
    <div className="grid grid-cols-[repeat(auto-fill,minmax(9.5rem,1fr))] gap-3">
        <StatCard
          label="Total owners"
          value={total}
          hint={total === 1 ? "1 account" : `${total} accounts`}
        />
        <StatCard
          label="Overdue"
          value={overdueCount}
          hint={overdueCount ? "Payment past due" : "All paid up"}
        />
        <StatCard
          label="Plan changes"
          value={upgradesError ? "—" : pending}
          hint={
            upgradesError
              ? "Couldn't load"
              : pending
                ? "Awaiting action"
                : "Nothing pending"
          }
          needsAction={!upgradesError && pending > 0}
        />
      <PlatformRow stats={stats} />
    </div>
  );
}

/**
 * Platform-wide counters — rendered only when /admin/stats answers.
 * `undefined` keeps skeletons in place (no layout shift once it lands);
 * `null` (endpoint missing or failed) drops the row entirely.
 */
function PlatformRow({ stats }: { stats?: PlatformStats | null }) {
  if (stats === null) return null;

  if (stats === undefined) {
    return (
      <TileSkeletons count={4} />
    );
  }

  return (
    <>
      <StatCard
        label="Houses"
        value={stats.houses}
        hint="Across all owners"
      />
      <StatCard
        label="Tenants"
        value={stats.tenants}
        hint="Registered accounts"
      />
      <StatCard
        label="Active tenancies"
        value={stats.activeTenancies}
        hint="Currently occupied"
      />
      <StatCard
        label="Unpaid bills"
        value={stats.unpaidBills}
        hint={
          stats.overdueBills
            ? `${stats.overdueBills} overdue`
            : "None overdue"
        }
      />
    </>
  );
}
