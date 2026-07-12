export type Tier = "FREE" | "STANDARD" | "PRO";

export const TIERS: Tier[] = ["FREE", "STANDARD", "PRO"];

export type Owner = {
  id: string;
  name: string;
  email: string;
  phone: string | null;
  active: boolean;
  tier: Tier;
  /**
   * Date the offline payment covers through; null = none. The API sends a
   * full ISO timestamp (e.g. "2026-12-31T00:00:00.000Z"); the UI normalizes
   * it to YYYY-MM-DD at the fetch boundary via `normalizeOwner()`.
   */
  tierPaidThru: string | null;
  /** Set once the owner requests cancel-at-period-end; null = not cancelled. */
  subscriptionCancelledAt: string | null;
  createdAt: string;
  _count: { houses: number };
};

export type UpgradeRequestStatus = "PENDING" | "HANDLED";

export type UpgradeRequest = {
  id: string;
  requestedTier: Tier;
  note: string | null;
  status: UpgradeRequestStatus;
  createdAt: string;
  owner: { id: string; name: string; email: string; tier: Tier };
};

/**
 * Platform-wide counters from GET /admin/stats. The endpoint may not be
 * deployed yet — consumers must tolerate a 404 and fall back to the older
 * per-list computations.
 */
export type PlatformStats = {
  owners: number;
  houses: number;
  tenants: number;
  activeTenancies: number;
  unpaidBills: number;
  overdueBills: number;
  pendingUpgradeRequests: number;
};

export type WaitlistStatusFilter = "PENDING" | "HANDLED" | "ALL";

/** A marketing-site access request (waitlist lead). PENDING ⇔ handledAt null. */
export type WaitlistLead = {
  id: string;
  email: string;
  name: string;
  /** Free-text "how many houses" answer from the marketing form. */
  houses: string;
  message: string | null;
  createdAt: string;
  updatedAt: string;
  handledAt: string | null;
};

/** A one-time credential to hand over (from create or reset-password). */
export type Credential = {
  title: string;
  email: string;
  password: string;
};

/**
 * An admin account row from GET /admin/admins. `isSelf` is computed
 * server-side (compared against the caller's id) so the console can grey out
 * self-actions without extra identity plumbing.
 */
export type AdminAccount = {
  id: string;
  name: string;
  email: string;
  active: boolean;
  mustChangePassword: boolean;
  createdAt: string;
  isSelf: boolean;
};

/** A page of results from a paginated admin list endpoint. */
export type Page<T> = {
  data: T[];
  total: number;
  page: number;
  limit: number;
};

export type TenancyStatus = "INVITED" | "ACTIVE" | "ARCHIVED";

/** Owner drill-down: profile + houses → rooms → tenancies + payments summary. */
export type OwnerDetail = {
  owner: Owner & { houseCount: number };
  houses: DetailHouse[];
  paymentsSummary: PaymentsSummary;
};

export type DetailHouse = {
  id: string;
  name: string;
  address: string;
  lockedAt: string | null;
  rooms: DetailRoom[];
};

export type DetailRoom = {
  id: string;
  name: string;
  capacity: number;
  /** Decimal serialised as a fixed 2-dp string. */
  monthlyRate: string;
  lockedAt: string | null;
  tenancies: DetailTenancy[];
};

export type DetailTenancy = {
  id: string;
  tenantName: string;
  status: TenancyStatus;
  monthlyRent: string;
  dueDay: number;
  moveIn: string;
};

/** Counts + fixed-2dp totals, one bucket per payment status plus the total. */
export type PaymentBucket = { count: number; total: string };
export type PaymentsSummary = {
  pending: PaymentBucket;
  accepted: PaymentBucket;
  rejected: PaymentBucket;
  total: PaymentBucket;
};

/**
 * Derived invite-code state from GET /admin/invite-codes: USED once consumed
 * by a registration, EXPIRED past `expiresAt` (voiding sets `expiresAt` to
 * now, so a voided code reads EXPIRED), ACTIVE otherwise.
 */
export type InviteCodeStatus = "ACTIVE" | "USED" | "EXPIRED";

/** Invite-code support lookup: the code row + tenancy/house/owner context. */
export type InviteCodeLookup = {
  id: string;
  code: string;
  tenancyId: string;
  expiresAt: string;
  usedAt: string | null;
  createdAt: string;
  status: InviteCodeStatus;
  tenancy: {
    id: string;
    tenantName: string;
    status: TenancyStatus;
    room: {
      id: string;
      name: string;
      house: {
        id: string;
        name: string;
        owner: { id: string; name: string; email: string };
      };
    };
  };
};

/** One admin action audit-trail row. */
export type AuditLog = {
  id: string;
  actorId: string;
  action: string;
  targetType: string;
  targetId: string | null;
  metadata: Record<string, unknown> | null;
  createdAt: string;
  /** Optional until the backend ships actor enrichment — tolerate absence. */
  actor?: { id: string; name: string | null; email: string | null } | null;
};

/** Result of a bulk "lock all over-cap" run (GET/POST return the same shape). */
export type LockOverCapSummary = {
  lockedHouseIds: string[];
  lockedRoomIds: string[];
  skippedOccupiedHouseIds: string[];
  skippedOccupiedRoomIds: string[];
  stillOverCap: boolean;
};

/** One house row on the admin lock-management view. */
export type LockHouseRow = {
  id: string;
  name: string;
  locked: boolean;
  roomCount: number;
  activeRoomCount: number;
  occupied: boolean;
  /** This house's active room count exceeds the tier's per-house room cap. */
  overCapRooms: boolean;
};

/** One room row on the admin lock-management view. */
export type LockRoomRow = {
  id: string;
  name: string;
  houseId: string;
  locked: boolean;
  occupied: boolean;
};

/** GET /admin/owners/:id/locks — lock state + occupancy + tier-cap context. */
export type OwnerLocks = {
  tier: Tier;
  caps: { houseCap: number | null; roomCap: number | null };
  usage: { activeHouses: number; totalHouses: number };
  overCap: boolean;
  overCapHouses: boolean;
  houses: LockHouseRow[];
  rooms: LockRoomRow[];
};

/** Ordering: tenant order lifecycle (mirrors backend `OrderStatus`). */
export type OrderStatus =
  | "PENDING"
  | "CONFIRMED"
  | "FULFILLED"
  | "DECLINED"
  | "CANCELLED"
  | "REFUNDED";

/** Ordering: tenant-requested delivery window (mirrors backend `OrderSlot`). */
export type OrderSlot = "MORNING" | "AFTERNOON" | "EVENING";

/** Derived bill status; VOIDED overrides the ledger-derived status. */
export type AdminOrderBillStatus =
  | "UNPAID"
  | "PARTIAL"
  | "PAID"
  | "OVERDUE"
  | "VOIDED";

export type AdminOrderLine = {
  name: string;
  quantity: number;
  /** Decimal serialised as a fixed 2-dp string. */
  unitPrice: string;
  lineTotal: string;
};

/**
 * One row from GET /admin/owners/:id/orders — a read-only support/oversight
 * view of one tenant order across an owner's houses.
 */
export type AdminOrder = {
  id: string;
  createdAt: string;
  status: OrderStatus;
  requestedSlot: OrderSlot | null;
  tenantName: string;
  houseName: string;
  roomName: string;
  lines: AdminOrderLine[];
  /** Decimal serialised as a fixed 2-dp string. */
  total: string;
  bill: { id: string; status: AdminOrderBillStatus } | null;
  /** Only set for REFUNDED orders: accepted-payments total on the linked bill. */
  refundDue: string | null;
};

/** Status counts across ALL of the owner's orders (ignores the status filter). */
export type AdminOrderCounts = Record<OrderStatus, number> & { total: number };

/** GET /admin/owners/:id/orders — cursor-paginated envelope + status counts. */
export type AdminOrdersPage = {
  items: AdminOrder[];
  nextCursor: string | null;
  counts: AdminOrderCounts;
};

/** Statement of account (mirrors the backend StatementData shape). */
export type Statement = {
  house: { name: string; address: string };
  ownerName: string;
  tenantName: string;
  roomName: string;
  period: { from: string; to: string };
  openingBalance: string;
  entries: {
    date: string;
    description: string;
    charge: string | null;
    payment: string | null;
    balance: string;
  }[];
  totals: { charges: string; payments: string };
  closingBalance: string;
  memos: {
    depositHeld: string;
    advanceHeld: string;
    pending: { count: number; total: string };
  };
  generatedAt: string;
};
