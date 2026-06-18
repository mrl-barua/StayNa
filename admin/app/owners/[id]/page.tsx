import { AppShell } from "@/components/app-shell";
import { OwnerDetailView } from "@/components/owner-detail";

export const dynamic = "force-dynamic";

export default function OwnerDetailPage({
  params,
}: {
  params: { id: string };
}) {
  return (
    <AppShell>
      <OwnerDetailView ownerId={params.id} />
    </AppShell>
  );
}
