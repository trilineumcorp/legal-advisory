import { PageHeader } from "@/components/layout/page-header";
import { EmptyState } from "@/components/ui/empty-state";
import { requirePermission } from "@/lib/auth/dal";
import { navItem, type NavKey } from "@/lib/navigation";

/**
 * Shared server component for console sections whose features are not built
 * yet. It still enforces the section's permission, so routes are protected
 * from day one.
 */
export async function SectionPage({ section }: { section: NavKey }) {
  const item = navItem(section);
  await requirePermission(item.permission);
  return (
    <>
      <PageHeader title={item.label} description={item.description} />
      <EmptyState title="Not available yet" message="This section is implemented in a later phase." />
    </>
  );
}
