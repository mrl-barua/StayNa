"use client";

import * as React from "react";
import {
  Check,
  ChevronLeft,
  ChevronRight,
  Inbox,
  Loader2,
} from "lucide-react";
import { toast } from "sonner";
import { Badge } from "@/components/ui/badge";
import { Button } from "@/components/ui/button";
import { Skeleton } from "@/components/ui/skeleton";
import {
  Table,
  TableBody,
  TableCell,
  TableHead,
  TableHeader,
  TableRow,
} from "@/components/ui/table";
import { clientFetch } from "@/lib/client-fetch";
import { cn } from "@/lib/utils";
import type { Page, WaitlistLead, WaitlistStatusFilter } from "@/lib/types";

const LIMIT = 20;

const STATUS_FILTERS: { value: WaitlistStatusFilter; label: string }[] = [
  { value: "PENDING", label: "Pending" },
  { value: "HANDLED", label: "Handled" },
  { value: "ALL", label: "All" },
];

function formatDate(iso: string) {
  return new Date(iso).toLocaleDateString(undefined, {
    year: "numeric",
    month: "short",
    day: "numeric",
  });
}

export function WaitlistView() {
  const [page, setPage] = React.useState<Page<WaitlistLead> | null>(null);
  const [error, setError] = React.useState<string | null>(null);
  const [pageNum, setPageNum] = React.useState(1);
  const [status, setStatus] = React.useState<WaitlistStatusFilter>("PENDING");
  const [busy, setBusy] = React.useState<string | null>(null);

  const load = React.useCallback(async () => {
    setError(null);
    const params = new URLSearchParams({
      status,
      page: String(pageNum),
      limit: String(LIMIT),
    });
    const res = await clientFetch<Page<WaitlistLead>>(
      `/api/waitlist?${params.toString()}`,
      undefined,
      "Could not load access requests.",
    );
    if (res.ok) {
      setPage(res.data);
    } else {
      setPage(null);
      setError(res.message);
    }
  }, [pageNum, status]);

  React.useEffect(() => {
    void load();
  }, [load]);

  function changeStatus(next: WaitlistStatusFilter) {
    setStatus(next);
    setPageNum(1);
  }

  async function markHandled(id: string) {
    if (busy) return;
    setBusy(id);
    const res = await clientFetch(
      `/api/waitlist/${id}/handle`,
      { method: "POST" },
      "Could not mark the request handled",
    );
    if (res.ok) {
      toast.success("Marked handled");
      await load();
    } else {
      toast.error(res.message);
    }
    setBusy(null);
  }

  const total = page?.total ?? null;
  const totalPages = total !== null ? Math.max(1, Math.ceil(total / LIMIT)) : 1;
  const rangeStart = total ? (pageNum - 1) * LIMIT + 1 : 0;
  const rangeEnd = total ? Math.min(pageNum * LIMIT, total) : 0;

  return (
    <div className="space-y-5">
      <div>
        <h1 className="font-display text-[44px] font-bold leading-[0.95] tracking-[-0.03em]">
          Access requests
        </h1>
        <p className="text-sm text-muted-foreground">
          People who asked for access via the marketing site, newest first.
          Reach out by email, then mark the request handled.
        </p>
      </div>

      <div className="flex flex-wrap items-center gap-2">
        <div
          className="flex items-center gap-1"
          role="group"
          aria-label="Filter by status"
        >
          {STATUS_FILTERS.map(({ value, label }) => (
            <Button
              key={value}
              variant={status === value ? "default" : "outline"}
              size="sm"
              aria-pressed={status === value}
              onClick={() => changeStatus(value)}
            >
              {label}
            </Button>
          ))}
        </div>
        {total !== null && (
          <span className="ml-auto text-sm text-muted-foreground">
            {total === 0
              ? "No requests"
              : `Showing ${rangeStart}–${rangeEnd} of ${total}`}
          </span>
        )}
      </div>

      <div className="overflow-hidden rounded-lg bg-card">
        {error ? (
          <div className="flex flex-col items-center gap-3 py-16 text-center">
            <p className="text-sm text-muted-foreground" role="alert">
              {error}
            </p>
            <Button variant="outline" size="sm" onClick={() => void load()}>
              Try again
            </Button>
          </div>
        ) : page === null ? (
          <LoadingTable />
        ) : total === 0 ? (
          <div className="flex flex-col items-center gap-2 py-16 text-center">
            <div className="flex h-12 w-12 items-center justify-center rounded-full bg-muted">
              <Inbox className="h-6 w-6 text-muted-foreground" />
            </div>
            <h2 className="text-base font-medium">No access requests</h2>
            <p className="max-w-xs text-sm text-muted-foreground">
              {status === "PENDING"
                ? "Nothing pending — new marketing-site sign-ups will appear here."
                : "No requests match this filter."}
            </p>
          </div>
        ) : (
          <Table>
            <TableHeader>
              <TableRow>
                <TableHead>Name</TableHead>
                <TableHead>Email</TableHead>
                <TableHead className="hidden sm:table-cell">Houses</TableHead>
                <TableHead className="hidden md:table-cell">Message</TableHead>
                <TableHead className="hidden sm:table-cell">
                  Requested
                </TableHead>
                <TableHead className="text-right">Status</TableHead>
              </TableRow>
            </TableHeader>
            <TableBody>
              {page.data.map((lead) => (
                <TableRow
                  key={lead.id}
                  className={cn(lead.handledAt && "text-muted-foreground")}
                >
                  <TableCell className="font-medium">
                    <span
                      className="block max-w-[10rem] truncate"
                      title={lead.name}
                    >
                      {lead.name}
                    </span>
                  </TableCell>
                  <TableCell>
                    <a
                      href={`mailto:${lead.email}`}
                      className="block max-w-[14rem] truncate text-primary underline-offset-4 hover:underline"
                      title={`Email ${lead.email}`}
                    >
                      {lead.email}
                    </a>
                  </TableCell>
                  <TableCell className="hidden sm:table-cell">
                    <span
                      className="block max-w-[8rem] truncate"
                      title={lead.houses}
                    >
                      {lead.houses}
                    </span>
                  </TableCell>
                  <TableCell className="hidden text-muted-foreground md:table-cell">
                    <span
                      className="block max-w-[18rem] truncate"
                      title={lead.message ?? undefined}
                    >
                      {lead.message ?? "—"}
                    </span>
                  </TableCell>
                  <TableCell className="hidden whitespace-nowrap text-muted-foreground sm:table-cell">
                    {formatDate(lead.createdAt)}
                  </TableCell>
                  <TableCell className="text-right">
                    {lead.handledAt ? (
                      <Badge
                        variant="success"
                        title={`Handled ${formatDate(lead.handledAt)}`}
                      >
                        <Check className="h-3 w-3" />
                        Handled {formatDate(lead.handledAt)}
                      </Badge>
                    ) : (
                      <Button
                        variant="outline"
                        size="sm"
                        disabled={busy === lead.id}
                        onClick={() => void markHandled(lead.id)}
                      >
                        {busy === lead.id && (
                          <Loader2 className="h-4 w-4 animate-spin" />
                        )}
                        Mark handled
                      </Button>
                    )}
                  </TableCell>
                </TableRow>
              ))}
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
          <Skeleton className="h-4 w-32" />
          <Skeleton className="h-4 w-48" />
          <Skeleton className="hidden h-4 w-24 sm:block" />
          <Skeleton className="ml-auto h-8 w-28 rounded-md" />
        </div>
      ))}
    </div>
  );
}
