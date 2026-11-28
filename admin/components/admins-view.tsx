"use client";

import * as React from "react";
import { CircleCheck, Ban, ShieldCheck } from "lucide-react";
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
import { AdminActions } from "@/components/admin-actions";
import { CreateAdminDialog } from "@/components/create-admin-dialog";
import { CredentialDialog } from "@/components/credential-dialog";
import { clientFetch } from "@/lib/client-fetch";
import { formatDate } from "@/lib/utils";
import type { AdminAccount, Credential } from "@/lib/types";

export function AdminsView() {
  const [admins, setAdmins] = React.useState<AdminAccount[] | null>(null);
  const [error, setError] = React.useState<string | null>(null);
  const [credential, setCredential] = React.useState<Credential | null>(null);

  const load = React.useCallback(async () => {
    setError(null);
    const res = await clientFetch<AdminAccount[]>(
      "/api/admins",
      undefined,
      "Could not load admins.",
    );
    if (!res.ok) {
      setError(res.message);
      return;
    }
    setAdmins(res.data);
  }, []);

  React.useEffect(() => {
    void load();
  }, [load]);

  function reload() {
    void load();
  }

  return (
    <div className="space-y-6">
      <div className="flex flex-wrap items-end justify-between gap-4">
        <div>
          <h1 className="font-display text-[44px] font-bold leading-[0.95] tracking-[-0.03em]">Admins</h1>
          <p className="text-sm text-muted-foreground">
            {admins !== null
              ? `${admins.length} admin${admins.length === 1 ? "" : "s"}`
              : "Loading admins…"}
          </p>
        </div>
        <CreateAdminDialog
          onCreated={(c) => {
            setCredential(c);
            reload();
          }}
        />
      </div>

      <div className="overflow-hidden rounded-lg bg-card">
        {error ? (
          <div className="flex flex-col items-center gap-3 py-16 text-center">
            <p className="text-sm text-muted-foreground">{error}</p>
            <Button variant="outline" size="sm" onClick={() => void load()}>
              Try again
            </Button>
          </div>
        ) : admins === null ? (
          <LoadingTable />
        ) : admins.length === 0 ? (
          <EmptyState />
        ) : (
          <Table>
            <TableHeader>
              <TableRow>
                <TableHead>Name</TableHead>
                <TableHead className="hidden sm:table-cell">Email</TableHead>
                <TableHead>Status</TableHead>
                <TableHead className="hidden md:table-cell">Created</TableHead>
                <TableHead className="w-12" />
              </TableRow>
            </TableHeader>
            <TableBody>
              {admins.map((a) => (
                <TableRow key={a.id}>
                  <TableCell>
                    <div className="min-w-0">
                      <span className="font-medium">{a.name}</span>
                      {a.isSelf && (
                        <span className="ml-1.5 text-xs text-muted-foreground">
                          (you)
                        </span>
                      )}
                      <div className="truncate text-xs text-muted-foreground sm:hidden">
                        {a.email}
                      </div>
                    </div>
                  </TableCell>
                  <TableCell className="hidden text-muted-foreground sm:table-cell">
                    {a.email}
                  </TableCell>
                  <TableCell>
                    <div className="flex flex-col items-start gap-0.5">
                      {a.active ? (
                        <Badge variant="success">
                          <CircleCheck className="h-3 w-3" />
                          Active
                        </Badge>
                      ) : (
                        <Badge variant="destructive">
                          <Ban className="h-3 w-3" />
                          Deactivated
                        </Badge>
                      )}
                      {a.mustChangePassword && (
                        <span className="text-xs text-muted-foreground">
                          Must change password
                        </span>
                      )}
                    </div>
                  </TableCell>
                  <TableCell className="hidden text-muted-foreground md:table-cell">
                    {formatDate(a.createdAt)}
                  </TableCell>
                  <TableCell onClick={(e) => e.stopPropagation()}>
                    <div className="flex items-center justify-end">
                      <AdminActions
                        admin={a}
                        onCredential={setCredential}
                        onChanged={reload}
                      />
                    </div>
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
      {Array.from({ length: 4 }).map((_, i) => (
        <div key={i} className="flex items-center gap-4 p-4">
          <Skeleton className="h-4 w-40" />
          <Skeleton className="hidden h-4 w-56 sm:block" />
          <Skeleton className="ml-auto h-5 w-20 rounded-full" />
        </div>
      ))}
    </div>
  );
}

function EmptyState() {
  return (
    <div className="flex flex-col items-center gap-2 py-16 text-center">
      <div className="flex h-12 w-12 items-center justify-center rounded-full bg-muted">
        <ShieldCheck className="h-6 w-6 text-muted-foreground" />
      </div>
      <h2 className="text-base font-medium">No admins yet</h2>
      <p className="max-w-xs text-sm text-muted-foreground">
        Add an admin to generate their login and hand over the credentials.
      </p>
    </div>
  );
}
