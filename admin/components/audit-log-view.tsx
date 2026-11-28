"use client";

import * as React from "react";
import {
  ChevronLeft,
  ChevronRight,
  Copy,
  ScrollText,
  Search,
  X,
} from "lucide-react";
import { toast } from "sonner";
import { Badge } from "@/components/ui/badge";
import { Button } from "@/components/ui/button";
import { Input } from "@/components/ui/input";
import { Skeleton } from "@/components/ui/skeleton";
import {
  Table,
  TableBody,
  TableCell,
  TableHead,
  TableHeader,
  TableRow,
} from "@/components/ui/table";
import type { AuditLog, Page } from "@/lib/types";

const LIMIT = 50;

const ACTION_LABEL: Record<string, string> = {
  SET_TIER: "Set tier",
  SET_ACTIVE: "Set active",
  RESET_PASSWORD: "Reset password",
  HANDLE_UPGRADE_REQUEST: "Handled upgrade request",
};

function formatWhen(iso: string) {
  return new Date(iso).toLocaleString(undefined, {
    year: "numeric",
    month: "short",
    day: "numeric",
    hour: "2-digit",
    minute: "2-digit",
  });
}

async function copyTargetId(id: string) {
  try {
    await navigator.clipboard.writeText(id);
    toast.success("Target id copied");
  } catch {
    toast.error("Could not copy the id");
  }
}

function describeMetadata(log: AuditLog): string | null {
  const m = log.metadata;
  if (!m || typeof m !== "object") return null;
  const parts = Object.entries(m)
    .filter(([, v]) => v !== null && v !== undefined)
    .map(([k, v]) => `${k}: ${String(v)}`);
  return parts.length ? parts.join(" · ") : null;
}

export function AuditLogView() {
  const [page, setPage] = React.useState<Page<AuditLog> | null>(null);
  const [error, setError] = React.useState<string | null>(null);
  const [pageNum, setPageNum] = React.useState(1);
  const [query, setQuery] = React.useState("");
  const [targetId, setTargetId] = React.useState("");

  const load = React.useCallback(async () => {
    setError(null);
    try {
      const params = new URLSearchParams({
        page: String(pageNum),
        limit: String(LIMIT),
      });
      if (targetId) params.set("targetId", targetId);
      const res = await fetch(`/api/audit-logs?${params.toString()}`);
      if (res.status === 401) {
        window.location.href = "/login";
        return;
      }
      if (!res.ok) throw new Error("Failed to load the audit log.");
      setPage((await res.json()) as Page<AuditLog>);
    } catch (e) {
      setError((e as Error).message);
    }
  }, [pageNum, targetId]);

  React.useEffect(() => {
    void load();
  }, [load]);

  // Debounce the target-id filter; reset to page 1 on change.
  React.useEffect(() => {
    const t = setTimeout(() => {
      setTargetId(query.trim());
      setPageNum(1);
    }, 250);
    return () => clearTimeout(t);
  }, [query]);

  const total = page?.total ?? null;
  const totalPages = total !== null ? Math.max(1, Math.ceil(total / LIMIT)) : 1;
  const rangeStart = total ? (pageNum - 1) * LIMIT + 1 : 0;
  const rangeEnd = total ? Math.min(pageNum * LIMIT, total) : 0;

  return (
    <div className="space-y-5">
      <div>
        <h1 className="font-display text-[44px] font-bold leading-[0.95] tracking-[-0.03em]">Audit log</h1>
        <p className="text-sm text-muted-foreground">
          Every mutating admin action, newest first.
        </p>
      </div>

      <div className="flex flex-wrap items-center gap-2">
        <div className="relative min-w-0 flex-1 sm:max-w-xs">
          <Search className="pointer-events-none absolute left-3 top-1/2 h-4 w-4 -translate-y-1/2 text-muted-foreground" />
          <Input
            type="search"
            value={query}
            onChange={(e) => setQuery(e.target.value)}
            placeholder="Filter by target id…"
            aria-label="Filter audit log by target id"
            className="pl-9"
          />
        </div>
        {query && (
          <Button variant="ghost" size="sm" onClick={() => setQuery("")}>
            <X className="h-4 w-4" />
            Clear
          </Button>
        )}
        {total !== null && (
          <span className="ml-auto text-sm text-muted-foreground">
            {total === 0
              ? "No entries"
              : `Showing ${rangeStart}–${rangeEnd} of ${total}`}
          </span>
        )}
      </div>

      <div className="overflow-hidden rounded-lg bg-card">
        {error ? (
          <div className="flex flex-col items-center gap-3 py-16 text-center">
            <p className="text-sm text-muted-foreground">{error}</p>
            <Button variant="outline" size="sm" onClick={() => void load()}>
              Try again
            </Button>
          </div>
        ) : page === null ? (
          <LoadingTable />
        ) : total === 0 ? (
          <div className="flex flex-col items-center gap-2 py-16 text-center">
            <div className="flex h-12 w-12 items-center justify-center rounded-full bg-muted">
              <ScrollText className="h-6 w-6 text-muted-foreground" />
            </div>
            <h2 className="text-base font-medium">No audit entries</h2>
            <p className="max-w-xs text-sm text-muted-foreground">
              {targetId
                ? "No actions recorded for that target."
                : "Admin actions will appear here as they happen."}
            </p>
          </div>
        ) : (
          <Table>
            <TableHeader>
              <TableRow>
                <TableHead>When</TableHead>
                <TableHead>Action</TableHead>
                <TableHead className="hidden sm:table-cell">Who</TableHead>
                <TableHead className="hidden sm:table-cell">Target</TableHead>
                <TableHead className="hidden md:table-cell">Details</TableHead>
              </TableRow>
            </TableHeader>
            <TableBody>
              {page.data.map((log) => {
                const meta = describeMetadata(log);
                return (
                  <TableRow key={log.id}>
                    <TableCell className="whitespace-nowrap text-muted-foreground">
                      {formatWhen(log.createdAt)}
                    </TableCell>
                    <TableCell>
                      <Badge variant="outline">
                        {ACTION_LABEL[log.action] ??
                          // Unmapped actions: "CREATE_EXPENSE" reads "Create expense".
                          log.action.charAt(0) +
                            log.action.slice(1).toLowerCase().replace(/_/g, " ")}
                      </Badge>
                    </TableCell>
                    {/* Actor ships in a later backend wave — tolerate absence. */}
                    <TableCell className="hidden text-muted-foreground sm:table-cell">
                      {log.actor?.name ?? log.actor?.email ?? "—"}
                    </TableCell>
                    <TableCell className="hidden font-mono text-xs text-muted-foreground sm:table-cell">
                      {log.targetType}
                      {log.targetId && (
                        <>
                          {" · "}
                          <button
                            type="button"
                            title={`Copy ${log.targetId}`}
                            aria-label={`Copy full target id ${log.targetId}`}
                            onClick={() => void copyTargetId(log.targetId!)}
                            className="inline-flex items-center gap-1 hover:text-foreground focus-visible:outline-none focus-visible:ring-2 focus-visible:ring-ring"
                          >
                            {log.targetId.slice(0, 8)}…
                            <Copy className="h-3 w-3" />
                          </button>
                        </>
                      )}
                    </TableCell>
                    <TableCell className="hidden text-xs text-muted-foreground md:table-cell">
                      {meta ?? "—"}
                    </TableCell>
                  </TableRow>
                );
              })}
            </TableBody>
          </Table>
        )}
      </div>

      {total !== null && total > 0 && (
        <div className="flex items-center justify-between gap-2">
          <p className="text-sm text-muted-foreground">
            Page {pageNum} of {totalPages}
          </p>
          <div className="flex gap-2">
            <Button
              variant="outline"
              size="sm"
              disabled={pageNum <= 1}
              onClick={() => setPageNum((p) => Math.max(1, p - 1))}
            >
              <ChevronLeft className="h-4 w-4" />
              Previous
            </Button>
            <Button
              variant="outline"
              size="sm"
              disabled={pageNum >= totalPages}
              onClick={() => setPageNum((p) => Math.min(totalPages, p + 1))}
            >
              Next
              <ChevronRight className="h-4 w-4" />
            </Button>
          </div>
        </div>
      )}
    </div>
  );
}

function LoadingTable() {
  return (
    <div className="divide-y">
      {Array.from({ length: 6 }).map((_, i) => (
        <div key={i} className="flex items-center gap-4 p-4">
          <Skeleton className="h-4 w-36" />
          <Skeleton className="h-5 w-24 rounded-full" />
          <Skeleton className="hidden h-4 w-40 sm:block" />
        </div>
      ))}
    </div>
  );
}
