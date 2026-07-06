import { AppShell } from "@/components/app-shell";
import { WaitlistView } from "@/components/waitlist-view";

export const dynamic = "force-dynamic";

export default function WaitlistPage() {
  return (
    <AppShell>
      <WaitlistView />
    </AppShell>
  );
}
