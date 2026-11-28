"use client";

import * as React from "react";
import Link from "next/link";
import { useRouter } from "next/navigation";
import {
  ArrowDown,
  ArrowUp,
  ArrowUpDown,
  Ban,
  ChevronLeft,
  ChevronRight,
  CircleCheck,
  ExternalLink,
  Search,
  SlidersHorizontal,
  Users,
  X,
} from "lucide-react";
import { Badge } from "@/components/ui/badge";
import { Button } from "@/components/ui/button";
import {
  DropdownMenu,
  DropdownMenuContent,
  DropdownMenuItem,
  DropdownMenuLabel,
  DropdownMenuSeparator,
  DropdownMenuTrigger,
} from "@/components/ui/dropdown-menu";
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
import { CreateOwnerDialog } from "@/components/create-owner-dialog";
import { CredentialDialog } from "@/components/credential-dialog";
import { OwnerActions } from "@/components/owner-actions";
import { StatCards } from "@/components/stat-cards";
import { UpgradeRequestsPanel } from "@/components/upgrade-requests-panel";
import { useUpgradeRequests } from "@/hooks/use-upgrade-requests";
import { clientFetch } from "@/lib/client-fetch";
import { cn, formatDate } from "@/lib/utils";
import { TIER_LABEL, isOverdue, normalizeOwner, tierBadgeVariant } from "@/lib/tiers";
import { TIERS } from "@/lib/types";
import type {
  Credential,
  Owner,
  Page,
  PlatformStats,
  Tier,
} from "@/lib/types";

const LIMIT = 20;

function initials(name: string) {
  return name
    .trim()
    .split(/\s+/)
    .slice(0, 2)
    .map((w) => w[0]?.toUpperCase() ?? "")
    .join("");
}

// Server-side sortable columns (per the /admin/owners contract).
type SortKey = "name" | "tier" | "createdAt";
type SortDir = "asc" | "desc";
type StatusFilter = "all" | "active" | "suspended";
type TierFilter = "all" | Tier;

const STATS_KEYS = [
  "owners",
  "houses",
  "tenants",
  "activeTenancies",
  "unpaidBills",
  "overdueBills",
  "pendingUpgradeRequests",
] as const;

/**
 * Accept the /admin/stats payload only when it carries every expected counter
 * — anything else (404 while the endpoint hasn't shipped, error body, shape
 * drift) means "no stats" and the dashboard falls back to the older per-list
 * computations.
 */
function parsePlatformStats(data: unknown): PlatformStats | null {
  const s = data as Partial<PlatformStats> | null;
  if (!s || STATS_KEYS.some((k) => typeof s[k] !== "number")) return null;
  return s as PlatformStats;
}

export function OwnersDashboard() {
  const router = useRouter();
  const [page, setPage] = React.useState<Page<Owner> | null>(null);
  const [error, setError] = React.useState<string | null>(null);
  const [credential, setCredential] = React.useState<Credential | null>(null);
  const [overdueTotal, setOverdueTotal] = React.useState<number | null>(null);
  // undefined = still loading, null = unavailable (endpoint 404s / bad shape).
  const [stats, setStats] = React.useState<PlatformStats | null | undefined>(
    undefined,
  );
  const {
    requests,
    error: upgradesError,
    reload: reloadRequests,
  } = useUpgradeRequests();

  const [query, setQuery] = React.useState("");
  const [search, setSearch] = React.useState("");
  const [pageNum, setPageNum] = React.useState(1);
  const [status, setStatus] = React.useState<StatusFilter>("all");
  const [tier, setTier] = React.useState<TierFilter>("all");
  const [sortKey, setSortKey] = React.useState<SortKey>("name");
  const [sortDir, setSortDir] = React.useState<SortDir>("asc");

  // Filters and sorting are pushed down to the API (with search and
  // pagination) so the totals and page contents reflect the whole data set.
  const load = React.useCallback(async () => {
    setError(null);
    try {
      const params = new URLSearchParams({
        page: String(pageNum),
        limit: String(LIMIT),
        sort: sortKey,
        order: sortDir,
      });
      if (search) params.set("search", search);
      if (status !== "all") {
        params.set("status", status === "active" ? "ACTIVE" : "SUSPENDED");
      }
      if (tier !== "all") params.set("tier", tier);
      const res = await fetch(`/api/owners?${params.toString()}`);
      if (res.status === 401) {
        window.location.href = "/login";
        return;
      }
      if (!res.ok) throw new Error("Failed to load owners.");
      const raw = (await res.json()) as Page<Owner>;
      setPage({ ...raw, data: raw.data.map(normalizeOwner) });
    } catch (e) {
      setError((e as Error).message);
    }
  }, [pageNum, search, status, tier, sortKey, sortDir]);

  React.useEffect(() => {
    void load();
  }, [load]);

  // The overdue stat is account-wide, not page-scoped — load it separately.
  // (/admin/stats has no owners-past-paid-through counter — its overdueBills
  // figure is about tenant bills — so this card keeps its own endpoint.)
  const reloadOverdue = React.useCallback(async () => {
    try {
      const res = await fetch("/api/owners/overdue");
      if (!res.ok) throw new Error();
      setOverdueTotal(((await res.json()) as Owner[]).length);
    } catch {
      setOverdueTotal(null);
    }
  }, []);

  // Platform-wide counters. A miss (endpoint not deployed, error) resolves to
  // null and the KPI cards fall back to the per-list numbers.
  const reloadStats = React.useCallback(async () => {
    const res = await clientFetch<PlatformStats>("/api/stats");
    setStats(res.ok ? parsePlatformStats(res.data) : null);
  }, []);

  React.useEffect(() => {
    void reloadOverdue();
    void reloadStats();
  }, [reloadOverdue, reloadStats]);

  // Debounce the search box; reset to page 1 whenever the term changes.
  React.useEffect(() => {
    const t = setTimeout(() => {
      setSearch(query.trim());
      setPageNum(1);
    }, 250);
    return () => clearTimeout(t);
  }, [query]);

  function reload() {
    void load();
    void reloadOverdue();
    void reloadStats();
  }

  // Marking a request handled must refresh the stats-backed pending count too,
  // or the KPI card would go stale next to the freshly-shrunk queue.
  const reloadUpgrades = React.useCallback(async () => {
    await Promise.all([reloadRequests(), reloadStats()]);
  }, [reloadRequests, reloadStats]);

  const refineActive = status !== "all" || tier !== "all";
  const filtersActive = search !== "" || refineActive;

  function clearFilters() {
    setQuery("");
    setStatus("all");
    setTier("all");
    setPageNum(1);
  }

  // Every filter/sort change restarts from page 1 — the result set changes.
  function changeStatus(s: StatusFilter) {
    setStatus(s);
    setPageNum(1);
  }

  function changeTier(t: TierFilter) {
    setTier(t);
    setPageNum(1);
  }

  function toggleSort(key: SortKey) {
    if (sortKey === key) {
      setSortDir((d) => (d === "asc" ? "desc" : "asc"));
    } else {
      setSortKey(key);
      setSortDir("asc");
    }
    setPageNum(1);
  }

  const total = page?.total ?? null;
  const totalPages = total !== null ? Math.max(1, Math.ceil(total / LIMIT)) : 1;
  const rangeStart = total ? (pageNum - 1) * LIMIT + 1 : 0;
  const rangeEnd = total ? Math.min(pageNum * LIMIT, total) : 0;

  return (
    <div className="space-y-8">
      <div className="flex flex-wrap items-end justify-between gap-4">
        <div>
          <h1 className="font-display text-[44px] font-bold leading-[0.95] tracking-[-0.03em]">Dashboard</h1>
          <p className="text-sm text-muted-foreground">
            {total !== null
              ? `${total} owner${total === 1 ? "" : "s"}${
                  overdueTotal ? ` · ${overdueTotal} overdue` : ""
                }`
              : "Loading owners…"}
          </p>
        </div>
        <CreateOwnerDialog
          onCreated={(c) => {
            setCredential(c);
            reload();
          }}
        />
      </div>

      <section id="overview" className="scroll-mt-20">
        <StatCards
          total={stats?.owners ?? total}
          overdue={overdueTotal}
          pendingUpgrades={
            stats ? stats.pendingUpgradeRequests : (requests?.length ?? null)
          }
          stats={stats}
          loading={page === null && error === null}
          error={error !== null}
          // With stats available the pending count doesn't depend on the
          // upgrade-requests list, so its failure only concerns the panel.
          upgradesError={upgradesError !== null && !stats}
          onRetry={reload}
        />
      </section>

      <section id="upgrade-requests" className="scroll-mt-20">
        <UpgradeRequestsPanel
          requests={requests}
          error={upgradesError}
          reload={reloadUpgrades}
        />
      </section>

      <section id="owners" className="scroll-mt-20 space-y-3">
        <div className="flex flex-wrap items-center gap-2">
          <div className="relative min-w-0 flex-1 sm:max-w-xs">
            <Search className="pointer-events-none absolute left-3 top-1/2 h-4 w-4 -translate-y-1/2 text-muted-foreground" />
            <Input
              type="search"
              value={query}
              onChange={(e) => setQuery(e.target.value)}
              placeholder="Search name or email…"
              aria-label="Search owners"
              className="pl-9"
            />
          </div>

          <FilterMenu
            status={status}
            tier={tier}
            onStatus={changeStatus}
            onTier={changeTier}
            active={refineActive}
          />

          {filtersActive && (
            <Button variant="ghost" size="sm" onClick={clearFilters}>
              <X className="h-4 w-4" />
              Clear
            </Button>
          )}

          {total !== null && (
            <span className="ml-auto text-sm text-muted-foreground">
              {total === 0
                ? "0 owners"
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
            filtersActive ? (
              <NoMatches onClear={clearFilters} />
            ) : (
              <EmptyState />
            )
          ) : (
            <Table>
              <TableHeader>
                <TableRow>
                  <SortHeader
                    label="Name"
                    sortKey="name"
                    active={sortKey}
                    dir={sortDir}
                    onSort={toggleSort}
                  />
                  <TableHead className="hidden sm:table-cell">Email</TableHead>
                  {/* Houses isn't a server-side sort per the contract. */}
                  <TableHead className="text-right">Houses</TableHead>
                  <SortHeader
                    label="Plan"
                    sortKey="tier"
                    active={sortKey}
                    dir={sortDir}
                    onSort={toggleSort}
                  />
                  <TableHead>Status</TableHead>
                  <SortHeader
                    label="Created"
                    sortKey="createdAt"
                    active={sortKey}
                    dir={sortDir}
                    onSort={toggleSort}
                    className="hidden md:table-cell"
                  />
                  <TableHead className="w-12" />
                </TableRow>
              </TableHeader>
              <TableBody>
                {page.data.map((o) => (
                  <TableRow
                    key={o.id}
                    className="cursor-pointer"
                    onClick={() => router.push(`/owners/${o.id}`)}
                  >
                    <TableCell>
                      <div className="flex items-center gap-3">
                        <span
                          aria-hidden
                          className="flex h-8 w-8 shrink-0 items-center justify-center rounded-full bg-muted text-xs font-medium text-muted-foreground"
                        >
                          {initials(o.name)}
                        </span>
                        <div className="min-w-0">
                          <Link
                            href={`/owners/${o.id}`}
                            className="truncate font-medium hover:underline"
                          >
                            {o.name}
                          </Link>
                          <div className="truncate text-xs text-muted-foreground sm:hidden">
                            {o.email}
                          </div>
                        </div>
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
                        <div className="flex items-center gap-1">
                          <Badge variant={tierBadgeVariant(o.tier)}>
                            {TIER_LABEL[o.tier]}
                          </Badge>
                          {o.subscriptionCancelledAt && (
                            <span
                              title="Cancels at period end"
                              className="text-xs text-muted-foreground"
                            >
                              (cancelling)
                            </span>
                          )}
                        </div>
                        {isOverdue(o) ? (
                          <span className="text-xs text-overdue">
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
                    {/* Keep the kebab (and its dialogs) from triggering the
                        row's navigate-to-detail click. */}
                    <TableCell onClick={(e) => e.stopPropagation()}>
                      <div className="flex items-center justify-end gap-1">
                        <Button
                          asChild
                          variant="ghost"
                          size="icon"
                          className="h-8 w-8"
                        >
                          <Link
                            href={`/owners/${o.id}`}
                            aria-label={`View ${o.name}`}
                          >
                            <ExternalLink className="h-4 w-4" />
                          </Link>
                        </Button>
                        <OwnerActions
                          owner={o}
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
      </section>

      <CredentialDialog
        credential={credential}
        onClose={() => setCredential(null)}
      />
    </div>
  );
}

function SortHeader({
  label,
  sortKey,
  active,
  dir,
  onSort,
  className,
}: {
  label: string;
  sortKey: SortKey;
  active: SortKey;
  dir: SortDir;
  onSort: (key: SortKey) => void;
  className?: string;
}) {
  const isActive = active === sortKey;
  return (
    <TableHead
      aria-sort={isActive ? (dir === "asc" ? "ascending" : "descending") : "none"}
      className={cn("p-0", className)}
    >
      <button
        type="button"
        onClick={() => onSort(sortKey)}
        className={cn(
          "flex h-12 w-full items-center gap-1 px-4 text-[13px] font-semibold transition-colors hover:text-foreground focus-visible:outline-none focus-visible:ring-2 focus-visible:ring-ring",
          className?.includes("text-right") && "justify-end",
          isActive ? "text-foreground" : "text-muted-foreground",
        )}
      >
        {label}
        {isActive ? (
          dir === "asc" ? (
            <ArrowUp className="h-3.5 w-3.5" />
          ) : (
            <ArrowDown className="h-3.5 w-3.5" />
          )
        ) : (
          <ArrowUpDown className="h-3.5 w-3.5 opacity-40" />
        )}
      </button>
    </TableHead>
  );
}

function FilterMenu({
  status,
  tier,
  onStatus,
  onTier,
  active,
}: {
  status: StatusFilter;
  tier: TierFilter;
  onStatus: (s: StatusFilter) => void;
  onTier: (t: TierFilter) => void;
  active: boolean;
}) {
  const statusOptions: { value: StatusFilter; label: string }[] = [
    { value: "all", label: "All statuses" },
    { value: "active", label: "Active" },
    { value: "suspended", label: "Suspended" },
  ];
  const tierOptions: { value: TierFilter; label: string }[] = [
    { value: "all", label: "All plans" },
    ...TIERS.map((t) => ({ value: t, label: TIER_LABEL[t] })),
  ];

  return (
    <DropdownMenu>
      <DropdownMenuTrigger asChild>
        <Button
          variant="outline"
          size="sm"
          className={cn(active && "bg-foreground text-background hover:bg-foreground/85")}
        >
          <SlidersHorizontal className="h-4 w-4" />
          Filters
        </Button>
      </DropdownMenuTrigger>
      <DropdownMenuContent align="end" className="w-44">
        <DropdownMenuLabel>Status</DropdownMenuLabel>
        {statusOptions.map((o) => (
          <DropdownMenuItem
            key={o.value}
            onSelect={() => onStatus(o.value)}
            className={cn(status === o.value && "font-medium text-primary")}
          >
            {o.label}
          </DropdownMenuItem>
        ))}
        <DropdownMenuSeparator />
        <DropdownMenuLabel>Plan</DropdownMenuLabel>
        {tierOptions.map((o) => (
          <DropdownMenuItem
            key={o.value}
            onSelect={() => onTier(o.value)}
            className={cn(tier === o.value && "font-medium text-primary")}
          >
            {o.label}
          </DropdownMenuItem>
        ))}
      </DropdownMenuContent>
    </DropdownMenu>
  );
}

function LoadingTable() {
  return (
    <div className="divide-y">
      {Array.from({ length: 5 }).map((_, i) => (
        <div key={i} className="flex items-center gap-4 p-4">
          <Skeleton className="h-8 w-8 shrink-0 rounded-full" />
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

function NoMatches({ onClear }: { onClear: () => void }) {
  return (
    <div className="flex flex-col items-center gap-3 py-16 text-center">
      <div className="flex h-12 w-12 items-center justify-center rounded-full bg-muted">
        <Search className="h-6 w-6 text-muted-foreground" />
      </div>
      <h2 className="text-base font-medium">No owners match your filters</h2>
      <Button variant="outline" size="sm" onClick={onClear}>
        Clear filters
      </Button>
    </div>
  );
}
