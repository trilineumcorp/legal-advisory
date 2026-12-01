import { hasPermission, type Permission, type PermissionHolder } from "@/lib/auth/permissions";

export interface NavItem {
  key: string;
  href: `/${string}`;
  label: string;
  description: string;
  /** Permission required to see the item and open the page. */
  permission: Permission;
  group: "Overview" | "Marketplace" | "Finance" | "Trust & safety" | "Operations" | "Administration";
}

/** Single source of truth for console sections, their routes and permissions. */
export const NAV_ITEMS = [
  {
    key: "dashboard",
    href: "/dashboard",
    label: "Dashboard",
    description: "Platform KPIs and health.",
    permission: "dashboard.read",
    group: "Overview",
  },
  {
    key: "analytics",
    href: "/analytics",
    label: "Analytics",
    description: "Growth, bookings, revenue and activity over time.",
    permission: "report.read",
    group: "Overview",
  },
  {
    key: "users",
    href: "/users",
    label: "Users",
    description: "Client and lawyer accounts.",
    permission: "user.read",
    group: "Marketplace",
  },
  {
    key: "lawyers",
    href: "/lawyers",
    label: "Lawyers",
    description: "Lawyer profiles and visibility.",
    permission: "lawyer.read",
    group: "Marketplace",
  },
  {
    key: "verifications",
    href: "/verifications",
    label: "Verifications",
    description: "Lawyer verification queue.",
    permission: "lawyer.verify",
    group: "Marketplace",
  },
  {
    key: "categories",
    href: "/categories",
    label: "Categories",
    description: "Legal category catalogue.",
    permission: "catalog.manage",
    group: "Marketplace",
  },
  {
    key: "services",
    href: "/services",
    label: "Services",
    description: "Service templates and price bounds.",
    permission: "catalog.manage",
    group: "Marketplace",
  },
  {
    key: "bookings",
    href: "/bookings",
    label: "Bookings",
    description: "Bookings, disputes and timelines.",
    permission: "booking.read",
    group: "Marketplace",
  },
  {
    key: "payments",
    href: "/payments",
    label: "Payments",
    description: "Payments and provider events.",
    permission: "payment.read",
    group: "Finance",
  },
  {
    key: "refunds",
    href: "/refunds",
    label: "Refunds",
    description: "Refund requests and status.",
    permission: "refund.read",
    group: "Finance",
  },
  {
    key: "payouts",
    href: "/payouts",
    label: "Payouts",
    description: "Lawyer payout batches.",
    permission: "payout.read",
    group: "Finance",
  },
  {
    key: "reviews",
    href: "/reviews",
    label: "Reviews",
    description: "Review moderation queue.",
    permission: "review.moderate",
    group: "Trust & safety",
  },
  {
    key: "documents",
    href: "/documents",
    label: "Documents",
    description: "Document metadata and quarantine.",
    permission: "document.read_private",
    group: "Trust & safety",
  },
  {
    key: "support",
    href: "/support",
    label: "Support",
    description: "Support tickets from clients and lawyers.",
    permission: "support.read",
    group: "Operations",
  },
  {
    key: "disputes",
    href: "/disputes",
    label: "Disputes",
    description: "Booking disputes and their decisions.",
    permission: "support.read",
    group: "Operations",
  },
  {
    key: "notifications",
    href: "/notifications",
    label: "Notifications",
    description: "Templates and delivery logs.",
    permission: "notification.manage",
    group: "Operations",
  },
  {
    key: "reports",
    href: "/reports",
    label: "Reports",
    description: "Financial and operational reports.",
    permission: "report.read",
    group: "Operations",
  },
  {
    key: "settings",
    href: "/settings",
    label: "Settings",
    description: "Platform settings and kill switches.",
    permission: "settings.read",
    group: "Administration",
  },
  {
    key: "audit-logs",
    href: "/audit-logs",
    label: "Audit logs",
    description: "Privileged and security events.",
    permission: "audit_log.read",
    group: "Administration",
  },
  {
    key: "admin-users",
    href: "/admin-users",
    label: "Admin users",
    description: "Staff accounts and MFA.",
    permission: "admin_user.manage",
    group: "Administration",
  },
  {
    key: "roles",
    href: "/roles",
    label: "Roles & permissions",
    description: "Staff roles and their permissions.",
    permission: "role.manage",
    group: "Administration",
  },
] as const satisfies readonly NavItem[];

export type NavKey = (typeof NAV_ITEMS)[number]["key"];

export function navItem(key: NavKey): NavItem {
  const item = NAV_ITEMS.find((i) => i.key === key);
  if (!item) throw new Error(`Unknown nav item: ${key}`);
  return item;
}

/** Items the holder may see, grouped in display order. */
export function visibleNav(holder: PermissionHolder | null): { group: NavItem["group"]; items: NavItem[] }[] {
  const groups: { group: NavItem["group"]; items: NavItem[] }[] = [];
  for (const item of NAV_ITEMS) {
    if (!hasPermission(holder, item.permission)) continue;
    let bucket = groups.find((g) => g.group === item.group);
    if (!bucket) {
      bucket = { group: item.group, items: [] };
      groups.push(bucket);
    }
    bucket.items.push(item);
  }
  return groups;
}
