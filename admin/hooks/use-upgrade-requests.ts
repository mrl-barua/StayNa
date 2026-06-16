"use client";

import * as React from "react";
import type { UpgradeRequest } from "@/lib/types";

/**
 * Fetches pending upgrade requests once and exposes a reload fn. Shared by the
 * overview stat card (count) and the upgrade-requests panel (list) so they stay
 * in sync from a single source. A failed load is treated as "none pending" —
 * the panel is non-critical and must not block the owners dashboard.
 */
export function useUpgradeRequests() {
  const [requests, setRequests] = React.useState<UpgradeRequest[] | null>(null);

  const reload = React.useCallback(async () => {
    try {
      const res = await fetch("/api/upgrade-requests");
      if (res.status === 401) {
        window.location.href = "/login";
        return;
      }
      if (!res.ok) throw new Error();
      setRequests((await res.json()) as UpgradeRequest[]);
    } catch {
      setRequests([]);
    }
  }, []);

  React.useEffect(() => {
    void reload();
  }, [reload]);

  return { requests, reload };
}
