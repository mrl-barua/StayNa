"use client";

import * as React from "react";
import { Ban, CircleCheck, KeyRound, MoreHorizontal } from "lucide-react";
import { toast } from "sonner";
import { Button } from "@/components/ui/button";
import {
  DropdownMenu,
  DropdownMenuContent,
  DropdownMenuItem,
  DropdownMenuTrigger,
} from "@/components/ui/dropdown-menu";
import { ConfirmDialog } from "@/components/confirm-dialog";
import { clientFetch } from "@/lib/client-fetch";
import type { AdminAccount, Credential } from "@/lib/types";

// Row actions for one admin account. Self-actions are blocked server-side
// (409) too, but the row's `isSelf` flag lets us disable the trigger
// entirely here rather than surface an error after the fact.
export function AdminActions({
  admin,
  onCredential,
  onChanged,
}: {
  admin: AdminAccount;
  onCredential: (c: Credential) => void;
  onChanged: () => void;
}) {
  const [confirm, setConfirm] = React.useState<
    "reset" | "suspend" | "activate" | null
  >(null);

  async function post(path: string) {
    const res = await clientFetch<Record<string, unknown>>(
      `/api/admins/${admin.id}${path}`,
      { method: "POST" },
      "Action failed",
    );
    if (!res.ok) throw new Error(res.message);
    return res.data;
  }

  async function resetPassword() {
    try {
      const data = await post("/reset-password");
      onCredential({
        title: `New password for ${admin.name}`,
        email: admin.email,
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
      toast.success(`${admin.name} deactivated`);
      onChanged();
    } catch (e) {
      toast.error((e as Error).message);
    }
  }

  async function activate() {
    try {
      await post("/activate");
      toast.success(`${admin.name} reactivated`);
      onChanged();
    } catch (e) {
      toast.error((e as Error).message);
    }
  }

  if (admin.isSelf) {
    return (
      <Button
        variant="ghost"
        size="icon"
        className="h-8 w-8"
        disabled
        aria-label="You cannot manage your own admin account here"
        title="You cannot manage your own admin account here"
      >
        <MoreHorizontal className="h-4 w-4" />
      </Button>
    );
  }

  return (
    <>
      <DropdownMenu>
        <DropdownMenuTrigger asChild>
          <Button
            variant="ghost"
            size="icon"
            className="h-8 w-8"
            aria-label={`Actions for ${admin.name}`}
          >
            <MoreHorizontal className="h-4 w-4" />
          </Button>
        </DropdownMenuTrigger>
        <DropdownMenuContent align="end">
          <DropdownMenuItem onSelect={() => setConfirm("reset")}>
            <KeyRound className="h-4 w-4" />
            Reset password
          </DropdownMenuItem>
          {admin.active ? (
            <DropdownMenuItem
              className="text-destructive focus:text-destructive"
              onSelect={() => setConfirm("suspend")}
            >
              <Ban className="h-4 w-4" />
              Deactivate
            </DropdownMenuItem>
          ) : (
            <DropdownMenuItem onSelect={() => setConfirm("activate")}>
              <CircleCheck className="h-4 w-4" />
              Activate
            </DropdownMenuItem>
          )}
        </DropdownMenuContent>
      </DropdownMenu>

      <ConfirmDialog
        open={confirm === "reset"}
        onOpenChange={(o) => setConfirm(o ? "reset" : null)}
        title={`Reset password for ${admin.name}?`}
        description="The current password stops working immediately and a new temporary password is generated."
        confirmLabel="Reset password"
        onConfirm={resetPassword}
      />
      <ConfirmDialog
        open={confirm === "suspend"}
        onOpenChange={(o) => setConfirm(o ? "suspend" : null)}
        title={`Deactivate ${admin.name}?`}
        description="They will be signed out and blocked from logging in until reactivated."
        confirmLabel="Deactivate"
        destructive
        onConfirm={suspend}
      />
      <ConfirmDialog
        open={confirm === "activate"}
        onOpenChange={(o) => setConfirm(o ? "activate" : null)}
        title={`Reactivate ${admin.name}?`}
        description="They will immediately be able to log in again with their existing password."
        confirmLabel="Activate"
        onConfirm={activate}
      />
    </>
  );
}
