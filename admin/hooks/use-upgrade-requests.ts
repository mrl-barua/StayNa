"use client";

import * as React from "react";
import { clientFetch } from "@/lib/client-fetch";
import type { UpgradeRequest } from "@/lib/types";

/**
 * Fetches pending upgrade requests once and exposes a reload fn. Shared by the
 * overview stat card (count) and the upgrade-requests panel (list) so they stay
 * in sync from a single source. A failed load surfaces as `error` (with
 * `requests` null) so the UI can distinguish "couldn't load" from "nothing
 * pending".
 */
export function useUpgradeRequests() {
  const [requests, setRequests] = React.useState<UpgradeRequest[] | null>(null);
  const [error, setError] = React.useState<string | null>(null);

  const reload = React.useCallback(async () => {
    setError(null);
    // Explicitly PENDING: this list feeds the "pending upgrades" stat card,
    // so it must stay pending-only. The panel loads HANDLED history itself.
    const res = await clientFetch<UpgradeRequest[]>(
      "/api/upgrade-requests?status=PENDING",
      undefined,
      "Could not load upgrade requests.",
    );
    if (res.ok) {
      setRequests(res.data);
    } else {
      setRequests(null);
      setError(res.message);
    }
  }, []);

  React.useEffect(() => {
    void reload();
  }, [reload]);

  return { requests, error, reload };
}
