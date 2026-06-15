"use client";

import * as React from "react";
import { ArrowRight, Loader2, Sparkles } from "lucide-react";
import { toast } from "sonner";
import { Badge } from "@/components/ui/badge";
import { Button } from "@/components/ui/button";
import {
  Card,
  CardDescription,
  CardHeader,
  CardTitle,
} from "@/components/ui/card";
import { TIER_LABEL, tierBadgeVariant } from "@/lib/tiers";
import type { UpgradeRequest } from "@/lib/types";

function formatDate(iso: string) {
  return new Date(iso).toLocaleDateString(undefined, {
    month: "short",
    day: "numeric",
  });
}

export function UpgradeRequestsPanel() {
  const [requests, setRequests] = React.useState<UpgradeRequest[] | null>(null);
  const [busy, setBusy] = React.useState<string | null>(null);

  const load = React.useCallback(async () => {
    try {
      const res = await fetch("/api/upgrade-requests");
      if (res.status === 401) {
        window.location.href = "/login";
        return;
      }
      if (!res.ok) throw new Error();
      setRequests((await res.json()) as UpgradeRequest[]);
    } catch {
      // A failed panel load is non-critical; leave it hidden rather than
      // blocking the owners dashboard below it.
      setRequests([]);
    }
  }, []);

  React.useEffect(() => {
    void load();
  }, [load]);

  async function markHandled(id: string) {
    setBusy(id);
    try {
      const res = await fetch(`/api/upgrade-requests/${id}/handle`, {
        method: "POST",
      });
      if (!res.ok) throw new Error();
      toast.success("Marked handled");
      await load();
    } catch {
      toast.error("Could not update the request");
    } finally {
      setBusy(null);
    }
  }

  // Hidden entirely when there's nothing pending — keeps the dashboard clean.
  if (!requests || requests.length === 0) return null;

  return (
    <Card>
      <CardHeader className="p-4 sm:p-6">
        <CardTitle className="flex items-center gap-2 text-base">
          <Sparkles className="h-4 w-4 text-primary" />
          Upgrade requests
          <Badge variant="default">{requests.length}</Badge>
        </CardTitle>
        <CardDescription>
          Set the owner&apos;s tier from their row below once payment clears,
          then mark the request handled.
        </CardDescription>
      </CardHeader>
      <div className="divide-y border-t">
        {requests.map((r) => (
          <div
            key={r.id}
            className="flex flex-wrap items-center gap-x-3 gap-y-2 p-4"
          >
            <div className="min-w-0 flex-1">
              <div className="truncate font-medium">{r.owner.name}</div>
              <div className="truncate text-xs text-muted-foreground">
                {r.owner.email} · {formatDate(r.createdAt)}
              </div>
              {r.note && (
                <p className="mt-1 text-sm text-muted-foreground">
                  &ldquo;{r.note}&rdquo;
                </p>
              )}
            </div>
            <div className="flex items-center gap-1.5">
              <Badge variant={tierBadgeVariant(r.owner.tier)}>
                {TIER_LABEL[r.owner.tier]}
              </Badge>
              <ArrowRight className="h-3.5 w-3.5 text-muted-foreground" />
              <Badge variant={tierBadgeVariant(r.requestedTier)}>
                {TIER_LABEL[r.requestedTier]}
              </Badge>
            </div>
            <Button
              variant="outline"
              size="sm"
              disabled={busy === r.id}
              onClick={() => void markHandled(r.id)}
            >
              {busy === r.id && <Loader2 className="h-4 w-4 animate-spin" />}
              Mark handled
            </Button>
          </div>
        ))}
      </div>
    </Card>
  );
}
