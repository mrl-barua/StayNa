"use client";

import * as React from "react";
import { Check, Copy, TriangleAlert } from "lucide-react";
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
import { Label } from "@/components/ui/label";
import type { Credential } from "@/lib/types";

// The one-time credential reveal. Closing is intentionally limited to the
// "Done" button (no backdrop/Esc dismiss) so the password can't be lost by a
// stray click — it is never retrievable again.
export function CredentialDialog({
  credential,
  onClose,
}: {
  credential: Credential | null;
  onClose: () => void;
}) {
  const [copied, setCopied] = React.useState(false);

  React.useEffect(() => {
    if (credential) setCopied(false);
  }, [credential]);

  async function copyPassword() {
    if (!credential) return;
    try {
      await navigator.clipboard.writeText(credential.password);
      setCopied(true);
      toast.success("Password copied to clipboard");
    } catch {
      toast.error("Couldn't copy — select and copy it manually");
    }
  }

  return (
    <Dialog open={Boolean(credential)} onOpenChange={() => undefined}>
      <DialogContent
        hideClose
        onInteractOutside={(e) => e.preventDefault()}
        onEscapeKeyDown={(e) => e.preventDefault()}
        className="max-w-md"
      >
        <DialogHeader>
          <DialogTitle>{credential?.title}</DialogTitle>
          <DialogDescription>
            Hand these credentials to the owner. The password is shown once.
          </DialogDescription>
        </DialogHeader>

        <div className="flex items-start gap-2 rounded-md bg-destructive/10 px-3 py-2 text-sm text-destructive">
          <TriangleAlert className="mt-0.5 h-4 w-4 shrink-0" />
          <span>Copy this password now — it won&apos;t be shown again.</span>
        </div>

        <div className="space-y-3">
          <div className="space-y-1.5">
            <Label>Email</Label>
            <div className="rounded-md border bg-muted px-3 py-2 font-mono text-sm">
              {credential?.email}
            </div>
          </div>
          <div className="space-y-1.5">
            <Label htmlFor="temp-password">Temporary password</Label>
            <div className="flex gap-2">
              <input
                id="temp-password"
                readOnly
                value={credential?.password ?? ""}
                className="flex-1 rounded-md border bg-muted px-3 py-2 font-mono text-sm"
                onFocus={(e) => e.currentTarget.select()}
              />
              <Button
                type="button"
                variant="outline"
                size="icon"
                onClick={copyPassword}
                aria-label="Copy password"
              >
                {copied ? (
                  <Check className="h-4 w-4 text-success" />
                ) : (
                  <Copy className="h-4 w-4" />
                )}
              </Button>
            </div>
          </div>
        </div>

        <DialogFooter>
          <Button onClick={onClose}>Done</Button>
        </DialogFooter>
      </DialogContent>
    </Dialog>
  );
}
