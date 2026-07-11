import { AppShell } from "@/components/app-shell";
import { AdminsView } from "@/components/admins-view";

export const dynamic = "force-dynamic";

export default function AdminsPage() {
  return (
    <AppShell>
      <AdminsView />
    </AppShell>
  );
}
