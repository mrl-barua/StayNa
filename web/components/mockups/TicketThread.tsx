import { Badge } from "@/components/ui/Badge";

export function TicketThread() {
  return (
    <div className="w-full rounded-2xl border border-line bg-paper p-4 shadow-soft">
      <div className="flex items-center justify-between gap-2">
        <Badge tone="accent">Maintenance</Badge>
        <Badge tone="partial">In progress</Badge>
      </div>
      <p className="mt-3 font-medium text-ink">Leaking faucet in Room 2</p>
      <div className="mt-3 space-y-2">
        <div className="max-w-[82%] rounded-2xl rounded-tl-sm bg-sand px-3 py-2 text-xs leading-relaxed text-ink-soft">
          The kitchen faucet keeps dripping. Photo attached.
        </div>
        <div className="ml-auto max-w-[82%] rounded-2xl rounded-tr-sm bg-clay-tint px-3 py-2 text-xs leading-relaxed text-clay-press">
          Noted — plumber comes Saturday AM. Salamat!
        </div>
      </div>
    </div>
  );
}
