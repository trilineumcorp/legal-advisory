import Link from "next/link";

import type { StaffRole } from "@/lib/auth/permissions";
import type { NavItem } from "@/lib/navigation";

const ROLE_LABELS: Record<StaffRole, string> = {
  SUPER_ADMIN: "Super admin",
  ADMIN: "Admin",
  SUPPORT: "Support",
};

export function Topbar({
  fullName,
  roles,
  groups,
}: {
  fullName: string;
  roles: StaffRole[];
  groups: { group: NavItem["group"]; items: NavItem[] }[];
}) {
  return (
    <header className="flex h-16 items-center gap-4 border-b border-slate-200 bg-white px-4 sm:px-6 lg:px-10">
      {/* Small screens: the sidebar is hidden, so its links are in a menu. */}
      <details className="relative lg:hidden">
        <summary className="cursor-pointer list-none rounded-md border border-slate-300 px-3 py-1.5 text-sm">
          Menu
        </summary>
        <nav
          aria-label="Main"
          className="absolute left-0 z-20 mt-2 max-h-[70vh] w-64 overflow-y-auto rounded-lg border border-slate-200 bg-white p-3 shadow-lg"
        >
          {groups.map(({ group, items }) => (
            <div key={group} className="mb-3">
              <p className="px-2 pb-1 text-xs font-medium text-slate-500">{group}</p>
              {items.map((item) => (
                <Link
                  key={item.key}
                  href={item.href}
                  className="block rounded px-2 py-1.5 text-sm hover:bg-slate-100"
                >
                  {item.label}
                </Link>
              ))}
            </div>
          ))}
        </nav>
      </details>
      <div className="ml-auto text-right">
        <p className="text-sm font-medium">{fullName}</p>
        <p className="text-xs text-slate-500">{roles.map((r) => ROLE_LABELS[r]).join(", ")}</p>
      </div>
      <Link href="/change-password" className="hidden text-sm text-slate-600 underline sm:inline">
        Password
      </Link>
      <form action="/api/auth/logout" method="post">
        <button
          type="submit"
          className="rounded-md border border-slate-300 px-3 py-1.5 text-sm hover:bg-slate-100"
        >
          Sign out
        </button>
      </form>
    </header>
  );
}
