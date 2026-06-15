"use client";

import * as React from "react";
import { Ban, CircleCheck, Users } from "lucide-react";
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
import { CreateOwnerDialog } from "@/components/create-owner-dialog";
import { CredentialDialog } from "@/components/credential-dialog";
import { OwnerActions } from "@/components/owner-actions";
import { UpgradeRequestsPanel } from "@/components/upgrade-requests-panel";
import { TIER_LABEL, isOverdue, tierBadgeVariant } from "@/lib/tiers";
import type { Credential, Owner } from "@/lib/types";

function formatDate(iso: string) {
  return new Date(iso).toLocaleDateString(undefined, {
    year: "numeric",
    month: "short",
    day: "numeric",
  });
}

export function OwnersDashboard() {
  const [owners, setOwners] = React.useState<Owner[] | null>(null);
  const [error, setError] = React.useState<string | null>(null);
  const [credential, setCredential] = React.useState<Credential | null>(null);

  const load = React.useCallback(async () => {
    setError(null);
    try {
      const res = await fetch("/api/owners");
      if (res.status === 401) {
        window.location.href = "/login";
        return;
      }
      if (!res.ok) throw new Error("Failed to load owners.");
      setOwners((await res.json()) as Owner[]);
    } catch (e) {
      setError((e as Error).message);
    }
  }, []);

  React.useEffect(() => {
    void load();
  }, [load]);

  const overdueCount = owners?.filter(isOverdue).length ?? 0;

  return (
    <div className="space-y-6">
      <div className="flex items-end justify-between gap-4">
        <div>
          <h1 className="text-2xl font-semibold tracking-tight">Owners</h1>
          <p className="text-sm text-muted-foreground">
            {owners
              ? `${owners.length} total${overdueCount ? ` · ${overdueCount} overdue` : ""}` : " "}
          </p>
        </div>
        <CreateOwnerDialog
          onCreated={(c) => {
            setCredential(c);
            void load();
          }}
        />
      </div>

      <UpgradeRequestsPanel />

      <div className="rounded-lg border bg-card">
        {error ? (
          <div className="flex flex-col items-center gap-3 py-16 text-center">
            <p className="text-sm text-muted-foreground">{error}</p>
            <Button variant="outline" size="sm" onClick={() => void load()}>
              Try again
            </Button>
          </div>
        ) : owners === null ? (
          <LoadingTable />
        ) : owners.length === 0 ? (
          <EmptyState />
        ) : (
          <Table>
            <TableHeader>
              <TableRow>
                <TableHead>Name</TableHead>
                <TableHead className="hidden sm:table-cell">Email</TableHead>
                <TableHead className="text-right">Houses</TableHead>
                <TableHead>Plan</TableHead>
                <TableHead>Status</TableHead>
                <TableHead className="hidden md:table-cell">Created</TableHead>
                <TableHead className="w-12" />
              </TableRow>
            </TableHeader>
            <TableBody>
              {owners.map((o) => (
                <TableRow key={o.id}>
                  <TableCell>
                    <div className="font-medium">{o.name}</div>
                    <div className="text-xs text-muted-foreground sm:hidden">
                      {o.email}
                    </div>
                  </TableCell>
                  <TableCell className="hidden text-muted-foreground sm:table-cell">
                    {o.email}
                  </TableCell>
                  <TableCell className="text-right tabular-nums">
                    {o._count.houses}
                  </TableCell>
                  <TableCell>
                    <div className="flex flex-col items-start gap-0.5">
                      <Badge variant={tierBadgeVariant(o.tier)}>
                        {TIER_LABEL[o.tier]}
                      </Badge>
                      {isOverdue(o) ? (
                        <span className="text-xs text-destructive">
                          Overdue
                        </span>
                      ) : (
                        o.tier !== "FREE" &&
                        o.tierPaidThru && (
                          <span className="text-xs text-muted-foreground">
                            Paid thru {formatDate(o.tierPaidThru)}
                          </span>
                        )
                      )}
                    </div>
                  </TableCell>
                  <TableCell>
                    {o.active ? (
                      <Badge variant="success">
                        <CircleCheck className="h-3 w-3" />
                        Active
                      </Badge>
                    ) : (
                      <Badge variant="destructive">
                        <Ban className="h-3 w-3" />
                        Suspended
                      </Badge>
                    )}
                  </TableCell>
                  <TableCell className="hidden text-muted-foreground md:table-cell">
                    {formatDate(o.createdAt)}
                  </TableCell>
                  <TableCell>
                    <OwnerActions
                      owner={o}
                      onCredential={setCredential}
                      onChanged={() => void load()}
                    />
                  </TableCell>
                </TableRow>
              ))}
            </TableBody>
          </Table>
        )}
      </div>

      <CredentialDialog
        credential={credential}
        onClose={() => setCredential(null)}
      />
    </div>
  );
}

function LoadingTable() {
  return (
    <div className="divide-y">
      {Array.from({ length: 5 }).map((_, i) => (
        <div key={i} className="flex items-center gap-4 p-4">
          <Skeleton className="h-4 w-40" />
          <Skeleton className="hidden h-4 w-56 sm:block" />
          <Skeleton className="ml-auto h-4 w-10" />
          <Skeleton className="h-5 w-20 rounded-full" />
        </div>
      ))}
    </div>
  );
}

function EmptyState() {
  return (
    <div className="flex flex-col items-center gap-2 py-16 text-center">
      <div className="flex h-12 w-12 items-center justify-center rounded-full bg-muted">
        <Users className="h-6 w-6 text-muted-foreground" />
      </div>
      <h2 className="text-base font-medium">No owners yet</h2>
      <p className="max-w-xs text-sm text-muted-foreground">
        Create an owner to generate their login and hand over the credentials.
      </p>
    </div>
  );
}
