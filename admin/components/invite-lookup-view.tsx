"use client";

import * as React from "react";
import Link from "next/link";
import { Ban, Check, Loader2, Search, SearchX, Ticket, TimerOff } from "lucide-react";
import { toast } from "sonner";
import { ConfirmDialog } from "@/components/confirm-dialog";
import { Badge } from "@/components/ui/badge";
import { Button } from "@/components/ui/button";
import { Card, CardContent } from "@/components/ui/card";
import { Input } from "@/components/ui/input";
import { Label } from "@/components/ui/label";
import { Skeleton } from "@/components/ui/skeleton";
import { clientFetch } from "@/lib/client-fetch";
import type { InviteCodeLookup, InviteCodeStatus } from "@/lib/types";

type LookupState =
  | { kind: "idle" }
  | { kind: "loading" }
  | { kind: "not-found"; code: string }
  | { kind: "error"; message: string; code: string }
  | { kind: "found"; invite: InviteCodeLookup };

const STATUS_META: Record<
  InviteCodeStatus,
  {
    label: string;
    variant: "default" | "success" | "destructive";
    icon: React.ComponentType<{ className?: string }>;
    hint: string;
  }
> = {
  ACTIVE: {
    label: "Active",
    variant: "default",
    icon: Ticket,
    hint: "This code can still be used to register the tenant account.",
  },
  USED: {
    label: "Used",
    variant: "success",
    icon: Check,
    hint: "Already consumed by a registration — it can't be voided or reused.",
  },
  EXPIRED: {
    label: "Expired",
    variant: "destructive",
    icon: TimerOff,
    hint: "Past its expiry (or voided) — registration rejects it.",
  },
};

function formatDateTime(iso: string) {
  return new Date(iso).toLocaleString(undefined, {
    year: "numeric",
    month: "short",
    day: "numeric",
    hour: "numeric",
    minute: "2-digit",
  });
}

export function InviteLookupView() {
  const [query, setQuery] = React.useState("");
  const [state, setState] = React.useState<LookupState>({ kind: "idle" });
  const [confirmVoidOpen, setConfirmVoidOpen] = React.useState(false);
  const voiding = React.useRef(false);

  const search = React.useCallback(async (raw: string) => {
    const code = raw.trim().toUpperCase();
    if (!code) return;
    setState({ kind: "loading" });
    const res = await clientFetch<InviteCodeLookup>(
      `/api/invite-codes?code=${encodeURIComponent(code)}`,
      undefined,
      "Could not look up the invite code.",
    );
    if (res.ok) {
      setState({ kind: "found", invite: res.data });
    } else if (res.status === 404) {
      setState({ kind: "not-found", code });
    } else {
      setState({ kind: "error", message: res.message, code });
    }
  }, []);

  function onSubmit(e: React.FormEvent) {
    e.preventDefault();
    void search(query);
  }

  async function voidInvite(invite: InviteCodeLookup) {
    if (voiding.current) return;
    voiding.current = true;
    try {
      const res = await clientFetch(
        `/api/invite-codes/${invite.id}/void`,
        { method: "POST" },
        "Could not void the invite code.",
      );
      if (res.ok) {
        toast.success(`Invite code ${invite.code} voided`);
      } else {
        // e.g. 409 when a registration consumed the code first.
        toast.error(res.message);
      }
      // Either way, re-fetch so the display matches the server's truth.
      await search(invite.code);
    } finally {
      voiding.current = false;
    }
  }

  const searching = state.kind === "loading";

  return (
    <div className="space-y-5">
      <div>
        <h1 className="font-display text-[44px] font-bold leading-[0.95] tracking-[-0.03em]">Invite codes</h1>
        <p className="text-sm text-muted-foreground">
          Look up a tenant invite code to see its status and what it unlocks.
          Void a code that was sent to the wrong person — voiding expires it
          immediately and is recorded in the audit log.
        </p>
      </div>

      <form
        onSubmit={onSubmit}
        className="flex flex-wrap items-end gap-3"
        aria-label="Invite code lookup"
      >
        <div className="w-full max-w-xs space-y-2">
          <Label htmlFor="invite-code-query">Invite code</Label>
          <Input
            id="invite-code-query"
            value={query}
            onChange={(e) => setQuery(e.target.value)}
            placeholder="e.g. AB12CD34"
            maxLength={64}
            autoComplete="off"
            autoCapitalize="characters"
            spellCheck={false}
            className="font-mono uppercase"
          />
        </div>
        <Button type="submit" disabled={searching || !query.trim()}>
          {searching ? (
            <Loader2 className="h-4 w-4 animate-spin" />
          ) : (
            <Search className="h-4 w-4" />
          )}
          Look up
        </Button>
      </form>

      <div aria-live="polite">
        {state.kind === "idle" && (
          <EmptyPanel
            icon={Ticket}
            title="Search for an invite code"
            body="Enter the code exactly as it was shared with the tenant — case doesn't matter."
          />
        )}

        {state.kind === "loading" && <ResultSkeleton />}

        {state.kind === "not-found" && (
          <EmptyPanel
            icon={SearchX}
            title="No invite code found"
            body={`Nothing matches “${state.code}”. Check for typos — codes are letters and digits only.`}
          />
        )}

        {state.kind === "error" && (
          <div className="flex flex-col items-center gap-3 overflow-hidden rounded-lg bg-card py-16 text-center">
            <p className="text-sm text-muted-foreground" role="alert">
              {state.message}
            </p>
            <Button
              variant="outline"
              size="sm"
              onClick={() => void search(state.code)}
            >
              Try again
            </Button>
          </div>
        )}

        {state.kind === "found" && (
          <InviteResultCard
            invite={state.invite}
            onVoid={() => setConfirmVoidOpen(true)}
          />
        )}
      </div>

      {state.kind === "found" && (
        <ConfirmDialog
          open={confirmVoidOpen}
          onOpenChange={setConfirmVoidOpen}
          title={`Void invite code ${state.invite.code}?`}
          description={
            `The code will expire immediately and ${state.invite.tenancy.tenantName} ` +
            "won't be able to register with it. This can't be undone — you'd " +
            "need to issue a new code from the owner's app."
          }
          confirmLabel="Void code"
          destructive
          onConfirm={() => voidInvite(state.invite)}
        />
      )}
    </div>
  );
}

function InviteResultCard({
  invite,
  onVoid,
}: {
  invite: InviteCodeLookup;
  onVoid: () => void;
}) {
  const meta = STATUS_META[invite.status];
  const StatusIcon = meta.icon;
  const { tenancy } = invite;
  return (
    <Card>
      <CardContent className="space-y-5 p-6">
        <div className="flex flex-wrap items-center justify-between gap-3">
          <div className="flex items-center gap-3">
            <span className="font-mono text-xl font-semibold tracking-widest">
              {invite.code}
            </span>
            <Badge variant={meta.variant}>
              <StatusIcon className="h-3 w-3" />
              {meta.label}
            </Badge>
          </div>
          {invite.status === "ACTIVE" && (
            <Button variant="destructive" size="sm" onClick={onVoid}>
              <Ban className="h-4 w-4" />
              Void code
            </Button>
          )}
        </div>
        <p className="text-sm text-muted-foreground">{meta.hint}</p>

        <dl className="grid gap-x-8 gap-y-3 text-sm sm:grid-cols-2 lg:grid-cols-3">
          <Field label="Expires">{formatDateTime(invite.expiresAt)}</Field>
          <Field label="Used">
            {invite.usedAt ? formatDateTime(invite.usedAt) : "Not used"}
          </Field>
          <Field label="Created">{formatDateTime(invite.createdAt)}</Field>
          <Field label="Tenant">
            {tenancy.tenantName}
            <span className="text-muted-foreground">
              {" "}
              · {tenancy.status.toLowerCase()}
            </span>
          </Field>
          <Field label="Room · House">
            {tenancy.room.name} · {tenancy.room.house.name}
          </Field>
          <Field label="Owner">
            <Link
              href={`/owners/${tenancy.room.house.owner.id}`}
              className="text-primary underline-offset-4 hover:underline"
            >
              {tenancy.room.house.owner.name}
            </Link>
            <span className="block truncate text-muted-foreground">
              {tenancy.room.house.owner.email}
            </span>
          </Field>
        </dl>
      </CardContent>
    </Card>
  );
}

function Field({
  label,
  children,
}: {
  label: string;
  children: React.ReactNode;
}) {
  return (
    <div>
      <dt className="text-muted-foreground">{label}</dt>
      <dd className="mt-0.5 font-medium">{children}</dd>
    </div>
  );
}

function EmptyPanel({
  icon: Icon,
  title,
  body,
}: {
  icon: React.ComponentType<{ className?: string }>;
  title: string;
  body: string;
}) {
  return (
    <div className="flex flex-col items-center gap-2 overflow-hidden rounded-lg bg-card py-16 text-center">
      <div className="flex h-12 w-12 items-center justify-center rounded-full bg-muted">
        <Icon className="h-6 w-6 text-muted-foreground" />
      </div>
      <h2 className="text-base font-medium">{title}</h2>
      <p className="max-w-sm px-4 text-sm text-muted-foreground">{body}</p>
    </div>
  );
}

function ResultSkeleton() {
  return (
    <Card>
      <CardContent className="space-y-5 p-6">
        <div className="flex items-center gap-3">
          <Skeleton className="h-7 w-40" />
          <Skeleton className="h-5 w-20 rounded-full" />
        </div>
        <Skeleton className="h-4 w-72 max-w-full" />
        <div className="grid gap-x-8 gap-y-3 sm:grid-cols-2 lg:grid-cols-3">
          {Array.from({ length: 6 }).map((_, i) => (
            <div key={i} className="space-y-1.5">
              <Skeleton className="h-3.5 w-16" />
              <Skeleton className="h-4 w-32" />
            </div>
          ))}
        </div>
      </CardContent>
    </Card>
  );
}
