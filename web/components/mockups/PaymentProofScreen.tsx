import { Check, X } from "lucide-react";
import { StatusBar } from "./Chrome";

export function PaymentProofScreen() {
  return (
    <div className="flex h-[560px] flex-col bg-surface">
      <StatusBar />
      <div className="px-5 pb-2 pt-2">
        <h3 className="font-serif text-xl font-semibold text-ink">Payment review</h3>
        <p className="mt-1 text-xs text-ink-faint">J. Dela Cruz · Rent — June</p>
      </div>

      <div className="flex-1 px-5">
        <div className="flex items-baseline justify-between rounded-xl border border-line bg-paper px-4 py-3">
          <span className="text-xs text-ink-soft">Amount submitted</span>
          <span className="tnum text-lg font-bold text-ink">₱4,500.00</span>
        </div>

        {/* faux GCash receipt */}
        <div className="mt-3 overflow-hidden rounded-xl border border-line bg-paper">
          <div className="flex items-center gap-2 border-b border-line bg-sand px-3 py-2">
            <span aria-hidden className="h-2 w-2 rounded-full bg-sage" />
            <span className="text-[11px] font-medium text-ink-soft">GCash · Receipt</span>
          </div>
          <div className="space-y-2 p-4" aria-hidden>
            <div className="h-2 w-2/3 rounded bg-line" />
            <div className="h-2 w-1/2 rounded bg-line" />
            <div className="mt-3 h-9 w-3/5 rounded bg-sage/[0.16]" />
            <div className="h-2 w-3/4 rounded bg-line" />
            <div className="h-2 w-2/5 rounded bg-line" />
          </div>
        </div>
      </div>

      <div className="flex gap-3 px-5 pb-6 pt-3">
        <div className="flex h-11 flex-1 items-center justify-center gap-2 rounded-xl border border-line text-sm font-medium text-terracotta">
          <X className="h-4 w-4" aria-hidden /> Reject
        </div>
        <div className="flex h-11 flex-1 items-center justify-center gap-2 rounded-xl bg-sage text-sm font-medium text-paper">
          <Check className="h-4 w-4" aria-hidden /> Accept
        </div>
      </div>
    </div>
  );
}
