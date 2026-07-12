"use client";

import * as React from "react";
import { PackageSearch } from "lucide-react";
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
import { clientFetch } from "@/lib/client-fetch";
import { cn, formatDate, formatPeso } from "@/lib/utils";
import type {
  AdminOrder,
  AdminOrdersPage,
  AdminOrderBillStatus,
  OrderStatus,
} from "@/lib/types";

const LIMIT = 20;

type StatusFilter = OrderStatus | "ALL";

const STATUS_FILTERS: { value: StatusFilter; label: string }[] = [
  { value: "ALL", label: "All" },
  { value: "PENDING", label: "Pending" },
  { value: "CONFIRMED", label: "Confirmed" },
  { value: "FULFILLED", label: "Fulfilled" },
  { value: "CANCELLED", label: "Cancelled" },
  { value: "DECLINED", label: "Declined" },
  { value: "REFUNDED", label: "Refunded" },
];

const SLOT_LABEL: Record<string, string> = {
  MORNING: "Morning",
  AFTERNOON: "Afternoon",
  EVENING: "Evening",
};

const ORDER_STATUS_BADGE: Record<
  OrderStatus,
  { variant: "default" | "success" | "destructive" | "outline"; className?: string; label: string }
> = {
  PENDING: { variant: "outline", label: "Pending" },
  CONFIRMED: { variant: "default", label: "Confirmed" },
  FULFILLED: { variant: "success", label: "Fulfilled" },
  DECLINED: { variant: "destructive", label: "Declined" },
  CANCELLED: { variant: "outline", label: "Cancelled" },
  // Distinct from the rest — a refund is neither a plain success nor a
  // failure, so it gets its own (amber) treatment rather than reusing
  // destructive/success.
  REFUNDED: {
    variant: "outline",
    className:
      "border-amber-500/30 bg-amber-500/10 text-amber-700 dark:text-amber-400",
    label: "Refunded",
  },
};

const BILL_STATUS_BADGE: Record<
  AdminOrderBillStatus,
  { variant: "default" | "success" | "destructive" | "outline"; className?: string; label: string }
> = {
  UNPAID: { variant: "outline", label: "Unpaid" },
  PARTIAL: { variant: "default", label: "Partial" },
  PAID: { variant: "success", label: "Paid" },
  OVERDUE: { variant: "destructive", label: "Overdue" },
  VOIDED: {
    variant: "outline",
    className: "text-muted-foreground line-through",
    label: "Voided",
  },
};

function itemsSummary(order: AdminOrder): string {
  return order.lines.map((l) => `${l.quantity}× ${l.name}`).join(", ");
}

/**
 * Owner-detail "Orders" section (IMPROVEMENTS §6 — read-only ordering
 * visibility for support/oversight): status-count chips, a status filter, a
 * cursor-paginated table of orders across all of the owner's houses, and a
 * distinct Refunded badge style. Mirrors the locks section's loading/error/
 * empty-state conventions; "Load more" follows the cursor instead of paging
 * by number since the backend list is cursor-based.
 */
export function OrdersSection({ ownerId }: { ownerId: string }) {
  const [items, setItems] = React.useState<AdminOrder[] | null>(null);
  const [nextCursor, setNextCursor] = React.useState<string | null>(null);
  const [counts, setCounts] = React.useState<AdminOrdersPage["counts"] | null>(
    null,
  );
  const [error, setError] = React.useState<string | null>(null);
  const [loadingMore, setLoadingMore] = React.useState(false);
  const [status, setStatus] = React.useState<StatusFilter>("ALL");

  const fetchPage = React.useCallback(
    async (cursor: string | null) => {
      const params = new URLSearchParams({ limit: String(LIMIT) });
      if (status !== "ALL") params.set("status", status);
      if (cursor) params.set("cursor", cursor);
      return clientFetch<AdminOrdersPage>(
        `/api/owners/${ownerId}/orders?${params.toString()}`,
        undefined,
        "Failed to load orders.",
      );
    },
    [ownerId, status],
  );

  const load = React.useCallback(async () => {
    setError(null);
    setItems(null);
    const res = await fetchPage(null);
    if (!res.ok) {
      setError(res.message);
      return;
    }
    setItems(res.data.items);
    setNextCursor(res.data.nextCursor);
    setCounts(res.data.counts);
  }, [fetchPage]);

  React.useEffect(() => {
    void load();
  }, [load]);

  async function loadMore() {
    if (!nextCursor || loadingMore) return;
    setLoadingMore(true);
    const res = await fetchPage(nextCursor);
    if (!res.ok) {
      setError(res.message);
      setLoadingMore(false);
      return;
    }
    setItems((prev) => [...(prev ?? []), ...res.data.items]);
    setNextCursor(res.data.nextCursor);
    setCounts(res.data.counts);
    setLoadingMore(false);
  }

  return (
    <div className="space-y-3">
      <h2 className="text-sm font-medium text-muted-foreground">Orders</h2>

      {counts && (
        <div className="flex flex-wrap gap-2">
          {STATUS_FILTERS.map(({ value, label }) => (
            <Button
              key={value}
              variant={status === value ? "default" : "outline"}
              size="sm"
              aria-pressed={status === value}
              onClick={() => setStatus(value)}
            >
              {label}
              <Badge variant="outline" className="ml-1 border-none bg-background/60 px-1.5">
                {value === "ALL" ? counts.total : counts[value]}
              </Badge>
            </Button>
          ))}
        </div>
      )}

      {error ? (
        <Card className="flex flex-col items-center gap-3 py-12 text-center">
          <p className="text-sm text-muted-foreground">{error}</p>
          <Button variant="outline" size="sm" onClick={() => void load()}>
            Try again
          </Button>
        </Card>
      ) : items === null ? (
        <Card className="space-y-3 p-5">
          <Skeleton className="h-5 w-64" />
          <Skeleton className="h-32 w-full" />
        </Card>
      ) : items.length === 0 ? (
        <Card className="flex flex-col items-center gap-2 py-12 text-center">
          <div className="flex h-12 w-12 items-center justify-center rounded-full bg-muted">
            <PackageSearch className="h-6 w-6 text-muted-foreground" />
          </div>
          <h3 className="text-base font-medium">No orders</h3>
          <p className="max-w-xs text-sm text-muted-foreground">
            {status === "ALL"
              ? "This owner's tenants haven't placed any orders yet."
              : "No orders match this filter."}
          </p>
        </Card>
      ) : (
        <>
          <Card className="overflow-hidden">
            <Table>
              <TableHeader>
                <TableRow>
                  <TableHead>Date</TableHead>
                  <TableHead>Tenant</TableHead>
                  <TableHead>House / room</TableHead>
                  <TableHead>Items</TableHead>
                  <TableHead className="text-right">Total</TableHead>
                  <TableHead>Slot</TableHead>
                  <TableHead>Status</TableHead>
                  <TableHead>Bill</TableHead>
                </TableRow>
              </TableHeader>
              <TableBody>
                {items.map((order) => {
                  const statusBadge = ORDER_STATUS_BADGE[order.status];
                  const billBadge = order.bill
                    ? BILL_STATUS_BADGE[order.bill.status]
                    : null;
                  return (
                    <TableRow key={order.id}>
                      <TableCell className="whitespace-nowrap text-muted-foreground">
                        {formatDate(order.createdAt)}
                      </TableCell>
                      <TableCell className="font-medium">
                        {order.tenantName}
                      </TableCell>
                      <TableCell className="text-muted-foreground">
                        <span className="block max-w-[12rem] truncate" title={`${order.houseName} · ${order.roomName}`}>
                          {order.houseName} · {order.roomName}
                        </span>
                      </TableCell>
                      <TableCell className="text-muted-foreground">
                        <span
                          className="block max-w-[16rem] truncate"
                          title={itemsSummary(order)}
                        >
                          {itemsSummary(order)}
                        </span>
                      </TableCell>
                      <TableCell className="text-right tabular-nums">
                        {formatPeso(order.total)}
                        {order.status === "REFUNDED" && order.refundDue && (
                          <div className="text-xs text-amber-700 dark:text-amber-400">
                            {formatPeso(order.refundDue)} due back
                          </div>
                        )}
                      </TableCell>
                      <TableCell className="text-muted-foreground">
                        {order.requestedSlot
                          ? SLOT_LABEL[order.requestedSlot]
                          : "—"}
                      </TableCell>
                      <TableCell>
                        <Badge
                          variant={statusBadge.variant}
                          className={statusBadge.className}
                        >
                          {statusBadge.label}
                        </Badge>
                      </TableCell>
                      <TableCell>
                        {billBadge ? (
                          <Badge
                            variant={billBadge.variant}
                            className={cn("cursor-default", billBadge.className)}
                            title={`Bill ${order.bill!.id}`}
                          >
                            {billBadge.label}
                          </Badge>
                        ) : (
                          <span className="text-muted-foreground">—</span>
                        )}
                      </TableCell>
                    </TableRow>
                  );
                })}
              </TableBody>
            </Table>
          </Card>

          {nextCursor && (
            <div className="flex justify-center">
              <Button
                variant="outline"
                size="sm"
                disabled={loadingMore}
                onClick={() => void loadMore()}
              >
                {loadingMore ? "Loading…" : "Load more"}
              </Button>
            </div>
          )}
        </>
      )}
    </div>
  );
}
