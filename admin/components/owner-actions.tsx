"use client";

import * as React from "react";
import {
  Ban,
  CircleCheck,
  CreditCard,
  KeyRound,
  MoreHorizontal,
} from "lucide-react";
import { toast } from "sonner";
import { Button } from "@/components/ui/button";
import {
  DropdownMenu,
  DropdownMenuContent,
  DropdownMenuItem,
  DropdownMenuSeparator,
  DropdownMenuTrigger,
} from "@/components/ui/dropdown-menu";
import { ConfirmDialog } from "@/components/confirm-dialog";
import { ManageSubscriptionDialog } from "@/components/manage-subscription-dialog";
import type { Credential, Owner } from "@/lib/types";

export function OwnerActions({
  owner,
  onCredential,
  onChanged,
}: {
  owner: Owner;
  onCredential: (c: Credential) => void;
  onChanged: () => void;
}) {
  const [confirm, setConfirm] = React.useState<"reset" | "suspend" | null>(null);
  const [manageSub, setManageSub] = React.useState(false);

  async function post(path: string) {
    const res = await fetch(`/api/owners/${owner.id}${path}`, {
      method: "POST",
    });
    const data = (await res.json().catch(() => null)) as Record<
      string,
      unknown
    > | null;
    if (!res.ok) throw new Error((data?.message as string) ?? "Action failed");
    return data;
  }

  async function resetPassword() {
    try {
      const data = await post("/reset-password");
      onCredential({
        title: `New password for ${owner.name}`,
        email: owner.email,
        password: data?.temporaryPassword as string,
      });
      onChanged();
    } catch (e) {
      toast.error((e as Error).message);
    }
  }

  async function suspend() {
    try {
      await post("/deactivate");
      toast.success(`${owner.name} suspended`);
      onChanged();
    } catch (e) {
      toast.error((e as Error).message);
    }
  }

  async function activate() {
    try {
      await post("/activate");
      toast.success(`${owner.name} reactivated`);
      onChanged();
    } catch (e) {
      toast.error((e as Error).message);
    }
  }

  return (
    <>
      <DropdownMenu>
        <DropdownMenuTrigger asChild>
          <Button
            variant="ghost"
            size="icon"
            className="h-8 w-8"
            aria-label={`Actions for ${owner.name}`}
          >
            <MoreHorizontal className="h-4 w-4" />
          </Button>
        </DropdownMenuTrigger>
        <DropdownMenuContent align="end">
          <DropdownMenuItem onSelect={() => setManageSub(true)}>
            <CreditCard className="h-4 w-4" />
            Manage subscription
          </DropdownMenuItem>
          <DropdownMenuItem onSelect={() => setConfirm("reset")}>
            <KeyRound className="h-4 w-4" />
            Reset password
          </DropdownMenuItem>
          <DropdownMenuSeparator />
          {owner.active ? (
            <DropdownMenuItem
              className="text-destructive focus:text-destructive"
              onSelect={() => setConfirm("suspend")}
            >
              <Ban className="h-4 w-4" />
              Suspend
            </DropdownMenuItem>
          ) : (
            <DropdownMenuItem onSelect={() => void activate()}>
              <CircleCheck className="h-4 w-4" />
              Activate
            </DropdownMenuItem>
          )}
        </DropdownMenuContent>
      </DropdownMenu>

      <ConfirmDialog
        open={confirm === "reset"}
        onOpenChange={(o) => setConfirm(o ? "reset" : null)}
        title={`Reset password for ${owner.name}?`}
        description="The current password stops working immediately and a new temporary password is generated."
        confirmLabel="Reset password"
        onConfirm={resetPassword}
      />
      <ConfirmDialog
        open={confirm === "suspend"}
        onOpenChange={(o) => setConfirm(o ? "suspend" : null)}
        title={`Suspend ${owner.name}?`}
        description="They will be signed out and blocked from logging in until reactivated. Their data is kept."
        confirmLabel="Suspend"
        destructive
        onConfirm={suspend}
      />
      <ManageSubscriptionDialog
        owner={owner}
        open={manageSub}
        onOpenChange={setManageSub}
        onSaved={onChanged}
      />
    </>
  );
}
