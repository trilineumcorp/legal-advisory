import { redirect } from "next/navigation";

import { Sidebar } from "@/components/layout/sidebar";
import { Topbar } from "@/components/layout/topbar";
import { requireSession } from "@/lib/auth/dal";
import { visibleNav } from "@/lib/navigation";

/**
 * Authenticated console shell. The session check here renders the chrome;
 * every page also calls requirePermission() because layouts do not re-run on
 * client-side navigation, and the API checks every call again.
 */
export default async function ConsoleLayout({ children }: LayoutProps<"/">) {
  const session = await requireSession();
  if (session.passwordChangeRequired) redirect("/change-password");
  const groups = visibleNav(session);
  return (
    <div className="flex min-h-screen">
      <Sidebar groups={groups} />
      <div className="flex min-w-0 flex-1 flex-col">
        <Topbar fullName={session.fullName} roles={session.roles} groups={groups} />
        <main className="flex-1 px-4 py-8 sm:px-6 lg:px-10">{children}</main>
      </div>
    </div>
  );
}
