"use client";

import * as React from "react";
import { Loader2 } from "lucide-react";
import { toast } from "sonner";
import { Button } from "@/components/ui/button";
import {
  Dialog,
  DialogContent,
  DialogDescription,
  DialogFooter,
  DialogHeader,
  DialogTitle,
} from "@/components/ui/dialog";
import { Input } from "@/components/ui/input";
import { Label } from "@/components/ui/label";
import { cn } from "@/lib/utils";
import { TIER_LABEL, TIER_PRICE } from "@/lib/tiers";
import { TIERS, type Owner, type Tier } from "@/lib/types";

export function ManageSubscriptionDialog({
  owner,
  open,
  onOpenChange,
  onSaved,
}: {
  owner: Owner;
  open: boolean;
  onOpenChange: (open: boolean) => void;
  onSaved: () => void;
}) {
  const [tier, setTier] = React.useState<Tier>(owner.tier);
  const [paidThru, setPaidThru] = React.useState(owner.tierPaidThru ?? "");
  const [loading, setLoading] = React.useState(false);
  const [error, setError] = React.useState<string | null>(null);

  // Reset the form to the owner's current values each time it opens.
  React.useEffect(() => {
    if (open) {
      setTier(owner.tier);
      setPaidThru(owner.tierPaidThru ?? "");
      setError(null);
    }
  }, [open, owner]);

  // FREE is ₱0, so it carries no paid-through date.
  const dateDisabled = tier === "FREE";

  async function onSubmit(e: React.FormEvent) {
    e.preventDefault();
    setLoading(true);
    setError(null);
    try {
      const res = await fetch(`/api/owners/${owner.id}/subscription`, {
        method: "PATCH",
        headers: { "Content-Type": "application/json" },
        body: JSON.stringify({
          tier,
          tierPaidThru: dateDisabled || !paidThru ? null : paidThru,
        }),
      });
      const data = (await res.json().catch(() => null)) as {
        message?: string | string[];
      } | null;
      if (!res.ok) {
        const m = data?.message;
        setError(
          Array.isArray(m) ? m.join(" ") : (m ?? "Could not update the plan."),
        );
        return;
      }
      onOpenChange(false);
      toast.success(`${owner.name} set to ${TIER_LABEL[tier]}`);
      onSaved();
    } catch {
      setError("Cannot reach the server. Please try again.");
    } finally {
      setLoading(false);
    }
  }

  return (
    <Dialog
      open={open}
      onOpenChange={(o) => {
        if (loading) return;
        onOpenChange(o);
      }}
    >
      <DialogContent className="max-w-md">
        <DialogHeader>
          <DialogTitle>Manage subscription</DialogTitle>
          <DialogDescription>
            Set {owner.name}&apos;s tier and record the offline payment.
          </DialogDescription>
        </DialogHeader>
        <form onSubmit={onSubmit} className="space-y-4">
          <div className="space-y-1.5">
            <Label>Tier</Label>
            <div className="grid grid-cols-3 gap-2">
              {TIERS.map((t) => (
                <button
                  key={t}
                  type="button"
                  onClick={() => setTier(t)}
                  className={cn(
                    "flex flex-col items-center rounded-md border px-2 py-2 text-sm transition-colors",
                    tier === t
                      ? "border-primary bg-primary/10 text-primary"
                      : "border-input hover:bg-muted",
                  )}
                  aria-pressed={tier === t}
                >
                  <span className="font-medium">{TIER_LABEL[t]}</span>
                  <span className="text-xs text-muted-foreground">
                    {TIER_PRICE[t]}/mo
                  </span>
                </button>
              ))}
            </div>
          </div>

          <div className="space-y-1.5">
            <Label htmlFor="paidThru">
              Paid through{" "}
              <span className="text-muted-foreground">
                {dateDisabled ? "(n/a on Free)" : "(optional)"}
              </span>
            </Label>
            <div className="flex gap-2">
              <Input
                id="paidThru"
                type="date"
                value={dateDisabled ? "" : paidThru}
                disabled={dateDisabled}
                onChange={(e) => setPaidThru(e.target.value)}
              />
              {!dateDisabled && paidThru && (
                <Button
                  type="button"
                  variant="outline"
                  onClick={() => setPaidThru("")}
                >
                  Clear
                </Button>
              )}
            </div>
          </div>

          {error && (
            <p
              role="alert"
              className="rounded-md bg-destructive/10 px-3 py-2 text-sm text-destructive"
            >
              {error}
            </p>
          )}

          <DialogFooter className="gap-2 sm:gap-2">
            <Button
              type="button"
              variant="outline"
              onClick={() => onOpenChange(false)}
              disabled={loading}
            >
              Cancel
            </Button>
            <Button type="submit" disabled={loading}>
              {loading && <Loader2 className="h-4 w-4 animate-spin" />}
              Save
            </Button>
          </DialogFooter>
        </form>
      </DialogContent>
    </Dialog>
  );
}
