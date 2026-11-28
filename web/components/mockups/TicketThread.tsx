import { Badge } from "@/components/ui/Badge";

/** A maintenance ticket and its comment thread. */
export function TicketThread() {
  return (
    <div
      role="img"
      aria-label="A maintenance ticket in the StayNa app, in progress: a leaking faucet, with the owner's reply and the tenant's answer."
      className="mx-auto w-full max-w-md space-y-3"
    >
      <div className="rounded-3xl bg-surface p-5">
        <div className="flex items-center justify-between gap-4">
          <span className="text-small text-muted">Maintenance · filed Nov 25</span>
          <Badge tone="info">In progress</Badge>
        </div>
        <p className="mt-3 font-display text-title font-bold">Leaking faucet in the bathroom</p>
      </div>
      <p className="ml-auto w-fit max-w-[85%] rounded-3xl bg-ink px-5 py-3 text-surface">
        Plumber is coming on Saturday morning.
      </p>
      <p className="w-fit max-w-[85%] rounded-3xl bg-surface px-5 py-3">Thank you, I will be home.</p>
    </div>
  );
}
