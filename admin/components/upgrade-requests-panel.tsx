"use client";

import * as React from "react";
import { ArrowRight, Check, Loader2, Sparkles } from "lucide-react";
import { toast } from "sonner";
import { Badge } from "@/components/ui/badge";
import { Button } from "@/components/ui/button";
import {
  Card,
  CardDescription,
  CardHeader,
  CardTitle,
} from "@/components/ui/card";
import { Skeleton } from "@/components/ui/skeleton";
import { clientFetch } from "@/lib/client-fetch";
import { TIER_LABEL, tierBadgeVariant, tierRank } from "@/lib/tiers";
import type { UpgradeRequest, UpgradeRequestStatus } from "@/lib/types";

const TABS: { value: UpgradeRequestStatus; label: string }[] = [
  { value: "PENDING", label: "Pending" },
  { value: "HANDLED", label: "Handled" },
];

function formatDate(iso: string) {
  return new Date(iso).toLocaleDateString(undefined, {
    month: "short",
    day: "numeric",
  });
}

export function UpgradeRequestsPanel({
  requests,
  error,
  reload,
}: {
  /** Pending requests, shared with the stat card via useUpgradeRequests. */
  requests: UpgradeRequest[] | null;
  error: string | null;
  reload: () => Promise<void>;
}) {
  const [busy, setBusy] = React.useState<string | null>(null);
  const [tab, setTab] = React.useState<UpgradeRequestStatus>("PENDING");
  // Handled history is loaded lazily on first visit to the tab and cached
  // until a request is marked handled (which invalidates it).
  const [handled, setHandled] = React.useState<UpgradeRequest[] | null>(null);
  const [handledError, setHandledError] = React.useState<string | null>(null);
  const [handledLoading, setHandledLoading] = React.useState(false);

  const loadHandled = React.useCallback(async () => {
    setHandledLoading(true);
    setHandledError(null);
    const res = await clientFetch<UpgradeRequest[]>(
      "/api/upgrade-requests?status=HANDLED",
      undefined,
      "Could not load handled requests.",
    );
    if (res.ok) {
      setHandled(res.data);
    } else {
      setHandled(null);
      setHandledError(res.message);
    }
    setHandledLoading(false);
  }, []);

  React.useEffect(() => {
    if (tab === "HANDLED" && handled === null && !handledLoading) {
      void loadHandled();
    }
    // eslint-disable-next-line react-hooks/exhaustive-deps -- fire on tab switch / cache invalidation only
  }, [tab, handled, loadHandled]);

  async function markHandled(id: string) {
    setBusy(id);
    const res = await clientFetch(
      `/api/upgrade-requests/${id}/handle`,
      { method: "POST" },
      "Could not update the request",
    );
    if (res.ok) {
      toast.success("Marked handled");
      setHandled(null); // The history just changed — refetch on next look.
      await reload();
    } else {
      toast.error(res.message);
    }
    setBusy(null);
  }

  // A failed load must not masquerade as "nothing pending".
  if (error) {
    return (
      <Card className="flex flex-wrap items-center justify-between gap-3 p-4">
        <p className="text-sm text-muted-foreground" role="alert">
          {error}
        </p>
        <Button variant="outline" size="sm" onClick={() => void reload()}>
          Try again
        </Button>
      </Card>
    );
  }

  // The panel always renders now (it hosts the Handled history), so an empty
  // pending queue shows a one-line empty state instead of hiding entirely.
  const pendingCount = requests?.length ?? 0;
  const list = tab === "PENDING" ? requests : handled;

  return (
    <Card>
      <CardHeader className="p-4 sm:p-6">
        <div className="flex flex-wrap items-center justify-between gap-2">
          <CardTitle className="flex items-center gap-2 text-base">
            <Sparkles className="h-4 w-4 text-primary" />
            Plan change requests
            {pendingCount > 0 && <Badge variant="default">{pendingCount}</Badge>}
          </CardTitle>
          <div
            className="flex items-center gap-1"
            role="group"
            aria-label="Filter upgrade requests by status"
          >
            {TABS.map(({ value, label }) => (
              <Button
                key={value}
                variant={tab === value ? "default" : "outline"}
                size="sm"
                aria-pressed={tab === value}
                onClick={() => setTab(value)}
              >
                {label}
              </Button>
            ))}
          </div>
        </div>
        <CardDescription>
          {tab === "PENDING"
            ? "Set the owner's tier from their row below once payment clears, then mark the request handled."
            : "Already-handled requests, newest first — read-only history."}
        </CardDescription>
      </CardHeader>
      <div className="divide-y border-t">
        {/* `requests` is null while the pending list is in flight (a load
            failure takes the error branch above), mirrored by handledLoading
            for the history tab — either way, skeletons instead of a premature
            "nothing here". */}
        {tab === "PENDING" && requests === null ? (
          <LoadingRows />
        ) : tab === "HANDLED" && handledLoading ? (
          <LoadingRows />
        ) : tab === "HANDLED" && handledError ? (
          <div className="flex flex-wrap items-center justify-between gap-3 p-4">
            <p className="text-sm text-muted-foreground" role="alert">
              {handledError}
            </p>
            <Button
              variant="outline"
              size="sm"
              onClick={() => void loadHandled()}
            >
              Try again
            </Button>
          </div>
        ) : !list || list.length === 0 ? (
          <p className="p-4 text-sm text-muted-foreground">
            {tab === "PENDING"
              ? "Nothing pending — new upgrade requests appear here."
              : "No handled requests yet."}
          </p>
        ) : (
          list.map((r) => (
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
                {tierRank(r.requestedTier) < tierRank(r.owner.tier) && (
                  <Badge variant="outline">Downgrade</Badge>
                )}
              </div>
              {r.status === "HANDLED" ? (
                // Read-only: the payload carries no handled-at timestamp,
                // only the status, so the badge marks that it was handled.
                <Badge variant="success">
                  <Check className="h-3 w-3" />
                  Handled
                </Badge>
              ) : (
                <Button
                  variant="outline"
                  size="sm"
                  disabled={busy === r.id}
                  onClick={() => void markHandled(r.id)}
                >
                  {busy === r.id && <Loader2 className="h-4 w-4 animate-spin" />}
                  Mark handled
                </Button>
              )}
            </div>
          ))
        )}
      </div>
    </Card>
  );
}

function LoadingRows() {
  return (
    <>
      {Array.from({ length: 3 }).map((_, i) => (
        <div key={i} className="flex items-center gap-4 p-4">
          <div className="flex-1 space-y-2">
            <Skeleton className="h-4 w-40" />
            <Skeleton className="h-3 w-56" />
          </div>
          <Skeleton className="h-5 w-16 rounded-full" />
          <Skeleton className="h-5 w-16 rounded-full" />
        </div>
      ))}
    </>
  );
}
