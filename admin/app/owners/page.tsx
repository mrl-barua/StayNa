import { TopBar } from "@/components/top-bar";
import { OwnersDashboard } from "@/components/owners-dashboard";

export const dynamic = "force-dynamic";

export default function OwnersPage() {
  return (
    <div className="min-h-dvh">
      <TopBar />
      <main className="mx-auto max-w-6xl px-4 py-8">
        <OwnersDashboard />
      </main>
    </div>
  );
}
