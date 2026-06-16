export type Tier = "FREE" | "STANDARD" | "PRO";

export const TIERS: Tier[] = ["FREE", "STANDARD", "PRO"];

export type Owner = {
  id: string;
  name: string;
  email: string;
  phone: string | null;
  active: boolean;
  tier: Tier;
  /** Date (YYYY-MM-DD) the offline payment covers through; null = none. */
  tierPaidThru: string | null;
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

/** A one-time credential to hand over (from create or reset-password). */
export type Credential = {
  title: string;
  email: string;
  password: string;
};
