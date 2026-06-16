import { AppShell } from "@/components/app-shell";
import { OwnersDashboard } from "@/components/owners-dashboard";

export const dynamic = "force-dynamic";

export default function OwnersPage() {
  return (
    <AppShell>
      <OwnersDashboard />
    </AppShell>
  );
}
