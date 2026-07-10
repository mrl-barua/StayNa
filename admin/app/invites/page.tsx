import { AppShell } from "@/components/app-shell";
import { InviteLookupView } from "@/components/invite-lookup-view";

export const dynamic = "force-dynamic";

export default function InvitesPage() {
  return (
    <AppShell>
      <InviteLookupView />
    </AppShell>
  );
}
