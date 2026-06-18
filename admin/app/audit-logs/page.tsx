import { AppShell } from "@/components/app-shell";
import { AuditLogView } from "@/components/audit-log-view";

export const dynamic = "force-dynamic";

export default function AuditLogsPage() {
  return (
    <AppShell>
      <AuditLogView />
    </AppShell>
  );
}
