"use client";

import * as React from "react";
import { AlertTriangle, CircleCheck, Sparkles, Users } from "lucide-react";
import { Card } from "@/components/ui/card";
import { Skeleton } from "@/components/ui/skeleton";
import { cn } from "@/lib/utils";
import { isOverdue } from "@/lib/tiers";
import type { Owner } from "@/lib/types";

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
  value: number;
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

export function StatCards({
  owners,
  pendingUpgrades,
}: {
  owners: Owner[] | null;
  pendingUpgrades: number | null;
}) {
  if (owners === null) {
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

  const total = owners.length;
  const active = owners.filter((o) => o.active).length;
  const overdue = owners.filter(isOverdue).length;
  const pending = pendingUpgrades ?? 0;

  return (
    <div className="grid grid-cols-2 gap-3 lg:grid-cols-4">
      <StatCard
        label="Total owners"
        value={total}
        hint={total === 1 ? "1 account" : `${total} accounts`}
        icon={Users}
        tone="primary"
      />
      <StatCard
        label="Active"
        value={active}
        hint={`${total - active} suspended`}
        icon={CircleCheck}
        tone="success"
      />
      <StatCard
        label="Overdue"
        value={overdue}
        hint={overdue ? "Payment past due" : "All paid up"}
        icon={AlertTriangle}
        tone={overdue ? "warning" : "neutral"}
      />
      <StatCard
        label="Pending upgrades"
        value={pending}
        hint={pending ? "Awaiting action" : "Nothing pending"}
        icon={Sparkles}
        tone={pending ? "primary" : "neutral"}
      />
    </div>
  );
}
