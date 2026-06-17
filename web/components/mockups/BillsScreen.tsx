import { Badge } from "@/components/ui/Badge";
import { StatusBar, PillNav } from "./Chrome";

const bills = [
  { title: "Rent — June 2026", meta: "Room 2 · due Jun 5", amount: "₱4,500.00", tone: "paid", status: "Paid" },
  { title: "Electricity", meta: "June share · due Jun 10", amount: "₱612.50", tone: "partial", status: "Partial" },
  { title: "Water", meta: "June share · due Jun 10", amount: "₱180.00", tone: "overdue", status: "Overdue" },
  { title: "Guest fee — Ana", meta: "June · due Jun 5", amount: "₱500.00", tone: "neutral", status: "Unpaid" },
] as const;

export function BillsScreen() {
  return (
    <div className="flex h-[560px] flex-col bg-surface">
      <StatusBar />
      <div className="px-5 pb-3 pt-2">
        <p className="text-[11px] font-medium uppercase tracking-wide text-ink-faint">
          Sunrise Boarding House
        </p>
        <h3 className="mt-0.5 font-serif text-2xl font-semibold text-ink">Bills</h3>
      </div>
      <div className="flex-1 overflow-hidden">
        <ul className="divide-y divide-line">
          {bills.map((b) => (
            <li key={b.title} className="flex items-center gap-3 px-5 py-[14px]">
              <div className="flex-1">
                <p className="text-sm font-medium text-ink">{b.title}</p>
                <p className="mt-0.5 text-xs text-ink-faint">{b.meta}</p>
              </div>
              <div className="text-right">
                <p className="tnum text-sm font-semibold text-ink">{b.amount}</p>
                <div className="mt-1 flex justify-end">
                  <Badge tone={b.tone}>{b.status}</Badge>
                </div>
              </div>
            </li>
          ))}
        </ul>
      </div>
      <PillNav active="Bills" />
    </div>
  );
}
