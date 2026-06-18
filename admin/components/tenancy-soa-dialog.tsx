"use client";

import * as React from "react";
import { Loader2 } from "lucide-react";
import {
  Dialog,
  DialogContent,
  DialogDescription,
  DialogHeader,
  DialogTitle,
} from "@/components/ui/dialog";
import {
  Table,
  TableBody,
  TableCell,
  TableHead,
  TableHeader,
  TableRow,
} from "@/components/ui/table";
import { formatPeso } from "@/lib/utils";
import type { Statement } from "@/lib/types";

/**
 * Read-only statement-of-account viewer for support. Fetches the tenancy's
 * full-history SOA from the admin API (which bypasses owner-scoping and the
 * Pro gate) when opened.
 */
export function TenancySoaDialog({
  tenancyId,
  tenantName,
  open,
  onOpenChange,
}: {
  tenancyId: string | null;
  tenantName: string;
  open: boolean;
  onOpenChange: (open: boolean) => void;
}) {
  const [soa, setSoa] = React.useState<Statement | null>(null);
  const [error, setError] = React.useState<string | null>(null);
  const [loading, setLoading] = React.useState(false);

  React.useEffect(() => {
    if (!open || !tenancyId) return;
    let cancelled = false;
    setSoa(null);
    setError(null);
    setLoading(true);
    (async () => {
      try {
        const res = await fetch(`/api/tenancies/${tenancyId}/soa`);
        const data = (await res.json().catch(() => null)) as
          | (Statement & { message?: string | string[] })
          | null;
        if (!res.ok) {
          const m = data?.message;
          throw new Error(
            Array.isArray(m) ? m.join(" ") : (m ?? "Could not load the statement."),
          );
        }
        if (!cancelled) setSoa(data as Statement);
      } catch (e) {
        if (!cancelled) setError((e as Error).message);
      } finally {
        if (!cancelled) setLoading(false);
      }
    })();
    return () => {
      cancelled = true;
    };
  }, [open, tenancyId]);

  return (
    <Dialog open={open} onOpenChange={onOpenChange}>
      <DialogContent className="max-h-[85vh] max-w-2xl overflow-y-auto">
        <DialogHeader>
          <DialogTitle>Statement of account</DialogTitle>
          <DialogDescription>
            {tenantName}
            {soa ? ` · ${soa.roomName} · ${soa.house.name}` : ""}
          </DialogDescription>
        </DialogHeader>

        {loading ? (
          <div className="flex items-center justify-center gap-2 py-12 text-sm text-muted-foreground">
            <Loader2 className="h-4 w-4 animate-spin" />
            Loading statement…
          </div>
        ) : error ? (
          <p
            role="alert"
            className="rounded-md bg-destructive/10 px-3 py-2 text-sm text-destructive"
          >
            {error}
          </p>
        ) : soa ? (
          <div className="space-y-4">
            <div className="flex flex-wrap justify-between gap-2 text-sm text-muted-foreground">
              <span>
                {soa.period.from} → {soa.period.to}
              </span>
              <span>
                Opening balance:{" "}
                <span className="font-medium text-foreground">
                  {formatPeso(soa.openingBalance)}
                </span>
              </span>
            </div>

            <div className="rounded-lg border">
              <Table>
                <TableHeader>
                  <TableRow>
                    <TableHead>Date</TableHead>
                    <TableHead>Description</TableHead>
                    <TableHead className="text-right">Charge</TableHead>
                    <TableHead className="text-right">Payment</TableHead>
                    <TableHead className="text-right">Balance</TableHead>
                  </TableRow>
                </TableHeader>
                <TableBody>
                  {soa.entries.length === 0 ? (
                    <TableRow>
                      <TableCell
                        colSpan={5}
                        className="py-8 text-center text-sm text-muted-foreground"
                      >
                        No ledger activity in this period.
                      </TableCell>
                    </TableRow>
                  ) : (
                    soa.entries.map((e, i) => (
                      <TableRow key={i}>
                        <TableCell className="whitespace-nowrap tabular-nums">
                          {e.date}
                        </TableCell>
                        <TableCell>{e.description}</TableCell>
                        <TableCell className="text-right tabular-nums">
                          {e.charge ? formatPeso(e.charge) : "—"}
                        </TableCell>
                        <TableCell className="text-right tabular-nums text-success">
                          {e.payment ? formatPeso(e.payment) : "—"}
                        </TableCell>
                        <TableCell className="text-right font-medium tabular-nums">
                          {formatPeso(e.balance)}
                        </TableCell>
                      </TableRow>
                    ))
                  )}
                </TableBody>
              </Table>
            </div>

            <div className="grid gap-2 text-sm sm:grid-cols-3">
              <Memo label="Total charges" value={formatPeso(soa.totals.charges)} />
              <Memo
                label="Total payments"
                value={formatPeso(soa.totals.payments)}
              />
              <Memo
                label="Closing balance"
                value={formatPeso(soa.closingBalance)}
                strong
              />
            </div>

            <div className="grid gap-2 text-xs text-muted-foreground sm:grid-cols-3">
              <span>Deposit held: {formatPeso(soa.memos.depositHeld)}</span>
              <span>Advance held: {formatPeso(soa.memos.advanceHeld)}</span>
              <span>
                Pending: {soa.memos.pending.count} ·{" "}
                {formatPeso(soa.memos.pending.total)}
              </span>
            </div>
          </div>
        ) : null}
      </DialogContent>
    </Dialog>
  );
}

function Memo({
  label,
  value,
  strong,
}: {
  label: string;
  value: string;
  strong?: boolean;
}) {
  return (
    <div className="rounded-md border bg-muted/40 px-3 py-2">
      <p className="text-xs text-muted-foreground">{label}</p>
      <p
        className={
          strong ? "text-base font-semibold tabular-nums" : "tabular-nums"
        }
      >
        {value}
      </p>
    </div>
  );
}
