"use client";

import * as React from "react";
import {
  AlertTriangle,
  DoorOpen,
  Home,
  ReceiptText,
  Sparkles,
  Users,
  UsersRound,
} from "lucide-react";
import { Button } from "@/components/ui/button";
import { Card } from "@/components/ui/card";
import { Skeleton } from "@/components/ui/skeleton";
import { cn } from "@/lib/utils";
import type { PlatformStats } from "@/lib/types";

type Tone = "neutral" | "success" | "warning" | "primary";

const TONE_CLASSES: Record<Tone, string> = {
  neutral: "bg-muted text-muted-foreground",
  success: "bg-success/10 text-success",
  warning: "bg-destructive/10 text-destructive",
  primary: "bg-primary/10 text-primary",
};

function StatCard({
  label,
  value,
  hint,
  icon: Icon,
  tone,
}: {
  label: string;
  value: number | string;
  hint: string;
  icon: React.ComponentType<{ className?: string }>;
  tone: Tone;
}) {
  return (
    <Card className="p-4 transition-shadow hover:shadow-md">
      <div className="flex items-start justify-between gap-3">
        <div className="min-w-0">
          <p className="text-sm text-muted-foreground">{label}</p>
          <p className="mt-1 text-2xl font-semibold tabular-nums tracking-tight">
            {value}
          </p>
        </div>
        <div
          className={cn(
            "flex h-9 w-9 shrink-0 items-center justify-center rounded-lg",
            TONE_CLASSES[tone],
          )}
        >
          <Icon className="h-5 w-5" />
        </div>
      </div>
      <p className="mt-2 truncate text-xs text-muted-foreground">{hint}</p>
    </Card>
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
        className="flex flex-wrap items-center justify-between gap-3 p-4"
      >
        <div className="flex items-center gap-3">
          <div className="flex h-9 w-9 shrink-0 items-center justify-center rounded-lg bg-destructive/10 text-destructive">
            <AlertTriangle className="h-5 w-5" />
          </div>
          <p className="text-sm text-muted-foreground">
            Couldn&apos;t load the owner stats.
          </p>
        </div>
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
      <div className="grid grid-cols-1 gap-3 sm:grid-cols-3">
        {Array.from({ length: 3 }).map((_, i) => (
          <Card key={i} className="p-4">
            <Skeleton className="h-4 w-20" />
            <Skeleton className="mt-2 h-7 w-12" />
            <Skeleton className="mt-3 h-3 w-24" />
          </Card>
        ))}
      </div>
    );
  }

  const overdueCount = overdue ?? 0;
  const pending = pendingUpgrades ?? 0;

  return (
    <div className="space-y-3">
      <div className="grid grid-cols-1 gap-3 sm:grid-cols-3">
        <StatCard
          label="Total owners"
          value={total}
          hint={total === 1 ? "1 account" : `${total} accounts`}
          icon={Users}
          tone="primary"
        />
        <StatCard
          label="Overdue"
          value={overdueCount}
          hint={overdueCount ? "Payment past due" : "All paid up"}
          icon={AlertTriangle}
          tone={overdueCount ? "warning" : "neutral"}
        />
        <StatCard
          label="Pending upgrades"
          value={upgradesError ? "—" : pending}
          hint={
            upgradesError
              ? "Couldn't load"
              : pending
                ? "Awaiting action"
                : "Nothing pending"
          }
          icon={Sparkles}
          tone={!upgradesError && pending ? "primary" : "neutral"}
        />
      </div>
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
      <div className="grid grid-cols-2 gap-3 lg:grid-cols-4">
        {Array.from({ length: 4 }).map((_, i) => (
          <Card key={i} className="p-4">
            <Skeleton className="h-4 w-20" />
            <Skeleton className="mt-2 h-7 w-12" />
            <Skeleton className="mt-3 h-3 w-24" />
          </Card>
        ))}
      </div>
    );
  }

  return (
    <div className="grid grid-cols-2 gap-3 lg:grid-cols-4">
      <StatCard
        label="Houses"
        value={stats.houses}
        hint="Across all owners"
        icon={Home}
        tone="neutral"
      />
      <StatCard
        label="Tenants"
        value={stats.tenants}
        hint="Registered accounts"
        icon={UsersRound}
        tone="neutral"
      />
      <StatCard
        label="Active tenancies"
        value={stats.activeTenancies}
        hint="Currently occupied"
        icon={DoorOpen}
        tone="success"
      />
      <StatCard
        label="Unpaid bills"
        value={stats.unpaidBills}
        hint={
          stats.overdueBills
            ? `${stats.overdueBills} overdue`
            : "None overdue"
        }
        icon={ReceiptText}
        tone={stats.overdueBills ? "warning" : "neutral"}
      />
    </div>
  );
}
