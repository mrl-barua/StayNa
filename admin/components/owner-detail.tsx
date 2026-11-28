"use client";

import * as React from "react";
import Link from "next/link";
import {
  ArrowLeft,
  Ban,
  Building2,
  CircleCheck,
  DoorOpen,
  FileText,
  Lock,
  Mail,
  Phone,
} from "lucide-react";
import { Badge } from "@/components/ui/badge";
import { Button } from "@/components/ui/button";
import { Card } from "@/components/ui/card";
import { Skeleton } from "@/components/ui/skeleton";
import { CredentialDialog } from "@/components/credential-dialog";
import { LocksSection } from "@/components/locks-section";
import { OrdersSection } from "@/components/orders-section";
import { OwnerActions } from "@/components/owner-actions";
import { TenancySoaDialog } from "@/components/tenancy-soa-dialog";
import { cn, formatDate, formatPeso } from "@/lib/utils";
import { TIER_LABEL, isOverdue, normalizeOwner, tierBadgeVariant } from "@/lib/tiers";
import type {
  Credential,
  DetailHouse,
  DetailTenancy,
  OwnerDetail,
  PaymentBucket,
} from "@/lib/types";

const STATUS_BADGE: Record<
  DetailTenancy["status"],
  { variant: "success" | "default" | "outline"; label: string }
> = {
  ACTIVE: { variant: "success", label: "Active" },
  INVITED: { variant: "default", label: "Invited" },
  ARCHIVED: { variant: "outline", label: "Archived" },
};

export function OwnerDetailView({ ownerId }: { ownerId: string }) {
  const [detail, setDetail] = React.useState<OwnerDetail | null>(null);
  const [error, setError] = React.useState<string | null>(null);
  const [credential, setCredential] = React.useState<Credential | null>(null);
  const [soa, setSoa] = React.useState<{ id: string; name: string } | null>(
    null,
  );

  const load = React.useCallback(async () => {
    setError(null);
    try {
      const res = await fetch(`/api/owners/${ownerId}/detail`);
      if (res.status === 401) {
        window.location.href = "/login";
        return;
      }
      if (res.status === 404) throw new Error("Owner not found.");
      if (!res.ok) throw new Error("Failed to load owner.");
      const raw = (await res.json()) as OwnerDetail;
      setDetail({ ...raw, owner: normalizeOwner(raw.owner) });
    } catch (e) {
      setError((e as Error).message);
    }
  }, [ownerId]);

  React.useEffect(() => {
    void load();
  }, [load]);

  return (
    <div className="space-y-6">
      <div>
        <Button asChild variant="ghost" size="sm" className="-ml-2">
          <Link href="/owners">
            <ArrowLeft className="h-4 w-4" />
            Back to owners
          </Link>
        </Button>
      </div>

      {error ? (
        <Card className="flex flex-col items-center gap-3 py-16 text-center">
          <p className="text-sm text-muted-foreground">{error}</p>
          <Button variant="outline" size="sm" onClick={() => void load()}>
            Try again
          </Button>
        </Card>
      ) : detail === null ? (
        <LoadingDetail />
      ) : (
        <>
          <OwnerHeader
            detail={detail}
            onCredential={setCredential}
            onChanged={() => void load()}
          />
          <PaymentsSummaryCards summary={detail.paymentsSummary} />
          <LocksSection ownerId={ownerId} />
          <HousesSection
            houses={detail.houses}
            onViewSoa={(id, name) => setSoa({ id, name })}
          />
          <OrdersSection ownerId={ownerId} />
        </>
      )}

      <TenancySoaDialog
        tenancyId={soa?.id ?? null}
        tenantName={soa?.name ?? ""}
        open={soa !== null}
        onOpenChange={(o) => !o && setSoa(null)}
      />
      <CredentialDialog
        credential={credential}
        onClose={() => setCredential(null)}
      />
    </div>
  );
}

function OwnerHeader({
  detail,
  onCredential,
  onChanged,
}: {
  detail: OwnerDetail;
  onCredential: (c: Credential) => void;
  onChanged: () => void;
}) {
  const o = detail.owner;
  return (
    <Card className="p-5">
      <div className="flex flex-wrap items-start justify-between gap-4">
        <div className="space-y-1">
          <div className="flex items-center gap-2">
            <h1 className="font-display text-[44px] font-bold leading-[0.95] tracking-[-0.03em]">{o.name}</h1>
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
          </div>
          <div className="flex flex-wrap gap-x-4 gap-y-1 text-sm text-muted-foreground">
            <span className="inline-flex items-center gap-1.5">
              <Mail className="h-3.5 w-3.5" />
              {o.email}
            </span>
            {o.phone && (
              <span className="inline-flex items-center gap-1.5">
                <Phone className="h-3.5 w-3.5" />
                {o.phone}
              </span>
            )}
            <span className="inline-flex items-center gap-1.5">
              <Building2 className="h-3.5 w-3.5" />
              {o.houseCount} house{o.houseCount === 1 ? "" : "s"}
            </span>
          </div>
        </div>
        <div className="flex items-start gap-2">
          <div className="flex flex-col items-end gap-1">
            <Badge variant={tierBadgeVariant(o.tier)}>{TIER_LABEL[o.tier]}</Badge>
            {o.subscriptionCancelledAt && (
              <Badge variant="outline">Cancels at period end</Badge>
            )}
            {isOverdue(o) ? (
              <span className="text-xs text-overdue">Payment overdue</span>
            ) : (
              o.tier !== "FREE" &&
              o.tierPaidThru && (
                <span className="text-xs text-muted-foreground">
                  Paid thru {formatDate(o.tierPaidThru)}
                </span>
              )
            )}
          </div>
          {/* Same actions as the table row kebab — reset password,
              suspend/activate, subscription, edit. */}
          <OwnerActions
            owner={o}
            onCredential={onCredential}
            onChanged={onChanged}
          />
        </div>
      </div>
    </Card>
  );
}

function PaymentsSummaryCards({
  summary,
}: {
  summary: OwnerDetail["paymentsSummary"];
}) {
  const items: { label: string; bucket: PaymentBucket; tone: string }[] = [
    { label: "Pending", bucket: summary.pending, tone: "text-partial" },
    { label: "Accepted", bucket: summary.accepted, tone: "text-paid" },
    { label: "Rejected", bucket: summary.rejected, tone: "text-overdue" },
    { label: "All payments", bucket: summary.total, tone: "text-foreground" },
  ];
  return (
    <div>
      <h2 className="mb-3 text-sm font-medium text-muted-foreground">
        Payments
      </h2>
      <div className="grid grid-cols-2 gap-3 lg:grid-cols-4">
        {items.map((it) => (
          <Card key={it.label} className="p-4">
            <p className="text-sm text-muted-foreground">{it.label}</p>
            <p className={cn("mt-1 text-lg font-semibold tabular-nums", it.tone)}>
              {formatPeso(it.bucket.total)}
            </p>
            <p className="mt-1 text-xs text-muted-foreground">
              {it.bucket.count} submission{it.bucket.count === 1 ? "" : "s"}
            </p>
          </Card>
        ))}
      </div>
    </div>
  );
}

function HousesSection({
  houses,
  onViewSoa,
}: {
  houses: DetailHouse[];
  onViewSoa: (tenancyId: string, tenantName: string) => void;
}) {
  return (
    <div className="space-y-3">
      <h2 className="text-sm font-medium text-muted-foreground">
        Houses, rooms &amp; tenants
      </h2>
      {houses.length === 0 ? (
        <Card className="py-12 text-center text-sm text-muted-foreground">
          This owner has no boarding houses yet.
        </Card>
      ) : (
        houses.map((house) => (
          <Card key={house.id} className="overflow-hidden">
            <div className="flex flex-wrap items-center justify-between gap-2 bg-background px-4 py-3">
              <div className="min-w-0">
                <div className="flex items-center gap-2 font-medium">
                  <Building2 className="h-4 w-4 text-muted-foreground" />
                  {house.name}
                  {house.lockedAt && (
                    <Lock className="h-3.5 w-3.5 text-muted-foreground" />
                  )}
                </div>
                <p className="truncate text-xs text-muted-foreground">
                  {house.address}
                </p>
              </div>
            </div>
            <div className="divide-y">
              {house.rooms.length === 0 ? (
                <p className="px-4 py-4 text-sm text-muted-foreground">
                  No active rooms.
                </p>
              ) : (
                house.rooms.map((room) => (
                  <div key={room.id} className="px-4 py-3">
                    <div className="flex flex-wrap items-center justify-between gap-2">
                      <div className="flex items-center gap-2 text-sm font-medium">
                        <DoorOpen className="h-4 w-4 text-muted-foreground" />
                        {room.name}
                        {room.lockedAt && (
                          <Lock className="h-3.5 w-3.5 text-muted-foreground" />
                        )}
                      </div>
                      <span className="text-xs text-muted-foreground">
                        {formatPeso(room.monthlyRate)}/mo · cap {room.capacity}
                      </span>
                    </div>
                    {room.tenancies.length === 0 ? (
                      <p className="mt-2 text-xs text-muted-foreground">
                        No active tenancies.
                      </p>
                    ) : (
                      <ul className="mt-2 space-y-1.5">
                        {room.tenancies.map((t) => {
                          const badge = STATUS_BADGE[t.status];
                          return (
                            <li
                              key={t.id}
                              className="flex flex-wrap items-center justify-between gap-2 rounded-md bg-muted/40 px-3 py-2"
                            >
                              <div className="flex items-center gap-2">
                                <span className="text-sm">{t.tenantName}</span>
                                <Badge variant={badge.variant}>
                                  {badge.label}
                                </Badge>
                              </div>
                              <div className="flex items-center gap-3">
                                <span className="text-xs text-muted-foreground">
                                  {formatPeso(t.monthlyRent)}/mo · due day{" "}
                                  {t.dueDay}
                                </span>
                                <Button
                                  variant="outline"
                                  size="sm"
                                  onClick={() => onViewSoa(t.id, t.tenantName)}
                                >
                                  <FileText className="h-3.5 w-3.5" />
                                  SOA
                                </Button>
                              </div>
                            </li>
                          );
                        })}
                      </ul>
                    )}
                  </div>
                ))
              )}
            </div>
          </Card>
        ))
      )}
    </div>
  );
}

function LoadingDetail() {
  return (
    <div className="space-y-6">
      <Card className="p-5">
        <Skeleton className="h-6 w-48" />
        <Skeleton className="mt-2 h-4 w-64" />
      </Card>
      <div className="grid grid-cols-2 gap-3 lg:grid-cols-4">
        {Array.from({ length: 4 }).map((_, i) => (
          <Card key={i} className="p-4">
            <Skeleton className="h-4 w-16" />
            <Skeleton className="mt-2 h-6 w-24" />
          </Card>
        ))}
      </div>
      <Skeleton className="h-40 w-full rounded-lg" />
    </div>
  );
}
