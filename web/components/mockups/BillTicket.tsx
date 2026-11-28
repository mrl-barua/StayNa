import { Badge } from "@/components/ui/Badge";

/** The app's bill ticket: butter for what is owed, three facts below the join. */
export function BillTicket() {
  return (
    <div
      role="img"
      aria-label="A rent bill in the StayNa app: ₱1,500 left to pay of ₱3,000, due Nov 29, 2026, partially paid."
      className="mx-auto w-full max-w-md"
    >
      <div className="rounded-t-3xl bg-butter p-5 pb-6">
        <p className="font-medium">Left to pay</p>
        <p className="mt-3 font-display text-7xl font-bold leading-[0.85] tracking-hero tabular-nums">
          ₱1,500
        </p>
        <div className="mt-6 h-3 rounded-full bg-surface">
          <div className="h-full w-1/2 rounded-full bg-ink" />
        </div>
        <div className="mt-2 flex justify-between text-small">
          <span>₱1,500 paid</span>
          <span>of ₱3,000</span>
        </div>
      </div>
      <div className="relative space-y-3 rounded-b-3xl bg-surface p-5 pt-6">
        {/* The two notches at the join. Ground-coloured: the ticket sits on the page ground. */}
        <span className="absolute -left-3 -top-3 h-6 w-6 rounded-full bg-ground" />
        <span className="absolute -right-3 -top-3 h-6 w-6 rounded-full bg-ground" />
        <div className="flex items-center justify-between gap-4">
          <span className="text-muted">Bill</span>
          <span className="font-semibold">November rent</span>
        </div>
        <div className="flex items-center justify-between gap-4">
          <span className="text-muted">Due</span>
          <span className="font-semibold">Nov 29, 2026</span>
        </div>
        <div className="flex items-center justify-between gap-4">
          <span className="text-muted">Status</span>
          <Badge tone="partial">Partial</Badge>
        </div>
      </div>
    </div>
  );
}
