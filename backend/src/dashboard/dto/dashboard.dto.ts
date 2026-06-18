/** One month of collected revenue for the dashboard trend chart. */
export interface RevenuePoint {
  /** YYYY-MM */
  month: string;
  /** ₱ collected that month, fixed 2-dp string. */
  collected: string;
}

/**
 * Owner-wide at-a-glance metrics for the Pro dashboard. All money is a fixed
 * 2-dp string (matches the rest of the API; the client parses with parseDecimal).
 */
export interface DashboardSummary {
  /** Current month-to-date window, inclusive. YYYY-MM-DD. */
  period: { from: string; to: string };
  revenue: {
    /** Accepted payments this calendar month (Manila). */
    collectedThisMonth: string;
    /** Total still owed across non-archived tenancies. */
    outstanding: string;
    /** Trailing 6 months, oldest → newest, zero-filled. */
    series: RevenuePoint[];
  };
  /** Payment submissions awaiting the owner's review. */
  pendingPayments: { count: number; total: string };
  /** Bills past due and not fully paid. */
  overdueBills: { count: number; total: string };
  /** Slots filled vs. total across non-archived rooms. rate is 0..1. */
  occupancy: { occupied: number; capacity: number; rate: number };
  tenants: { active: number };
  tickets: { open: number };
  /** ISO timestamp the summary was produced. */
  generatedAt: string;
}
