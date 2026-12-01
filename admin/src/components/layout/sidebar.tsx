import type { NavItem } from "@/lib/navigation";

import { NavLink } from "./nav-link";

export function Sidebar({ groups }: { groups: { group: NavItem["group"]; items: NavItem[] }[] }) {
  return (
    <aside className="hidden w-64 shrink-0 border-r border-slate-200 bg-white lg:block">
      <div className="px-6 py-5">
        <p className="text-xs font-semibold tracking-wider text-brand-600 uppercase">Legal Advisory</p>
        <p className="text-sm font-semibold">Admin console</p>
      </div>
      <nav aria-label="Main" className="space-y-6 px-3 pb-8">
        {groups.map(({ group, items }) => (
          <div key={group}>
            <p className="px-3 pb-1 text-xs font-medium text-slate-500">{group}</p>
            <ul className="space-y-0.5">
              {items.map((item) => (
                <li key={item.key}>
                  <NavLink href={item.href}>{item.label}</NavLink>
                </li>
              ))}
            </ul>
          </div>
        ))}
      </nav>
    </aside>
  );
}
