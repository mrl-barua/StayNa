import { FileDown } from "lucide-react";
import { Badge } from "@/components/ui/Badge";
import { cn } from "@/lib/utils";
import { StatusBar } from "./Chrome";

const rows = [
  { date: "Jun 1", desc: "Opening balance", note: "carried over", balance: "₱1,250.00", muted: true },
  { date: "Jun 1", desc: "Rent — June", note: "charge ₱4,500.00", balance: "₱5,750.00" },
  { date: "Jun 6", desc: "GCash payment", note: "paid ₱4,500.00", balance: "₱1,250.00" },
  { date: "Jun 10", desc: "Electricity", note: "charge ₱612.50", balance: "₱1,862.50" },
  { date: "Jun 14", desc: "Cash payment", note: "paid ₱1,000.00", balance: "₱862.50" },
];

export function SoaScreen() {
  return (
    <div className="flex h-[560px] flex-col bg-paper">
      <StatusBar />
      <div className="px-5 pb-3 pt-2">
        <div className="flex items-center justify-between gap-2">
          <h3 className="font-serif text-xl font-semibold leading-tight text-ink">
            Statement of Account
          </h3>
          <Badge tone="accent">Pro</Badge>
        </div>
        <p className="mt-1 text-xs text-ink-faint">Sunrise BH · Room 2 · J. Dela Cruz</p>
        <p className="text-xs text-ink-faint">Jun 1 – Jun 17, 2026</p>
      </div>

      <div className="flex-1 overflow-hidden px-5">
        <div className="grid grid-cols-[1fr_auto] gap-x-3 border-b border-line pb-2 text-[10px] font-semibold uppercase tracking-wide text-ink-faint">
          <span>Date · Entry</span>
          <span className="text-right">Balance</span>
        </div>
        <ul className="divide-y divide-line/70">
          {rows.map((r, i) => (
            <li key={i} className="grid grid-cols-[1fr_auto] items-center gap-x-3 py-[10px]">
              <div>
                <p className={cn("text-[13px]", r.muted ? "text-ink-soft" : "font-medium text-ink")}>
                  {r.desc}
                </p>
                <p className="tnum text-[11px] text-ink-faint">
                  {r.date} · {r.note}
                </p>
              </div>
              <span className="tnum text-right text-[13px] font-semibold text-ink">{r.balance}</span>
            </li>
          ))}
        </ul>
        <div className="mt-2 flex items-center justify-between rounded-xl bg-sand px-3 py-2.5">
          <span className="text-xs font-medium text-ink-soft">Closing balance</span>
          <span className="tnum text-sm font-bold text-ink">₱862.50</span>
        </div>
      </div>

      <div className="px-5 pb-5 pt-3">
        <div className="flex h-11 items-center justify-center gap-2 rounded-xl bg-clay text-sm font-medium text-sand">
          <FileDown className="h-4 w-4" aria-hidden />
          Export PDF
        </div>
      </div>
    </div>
  );
}
