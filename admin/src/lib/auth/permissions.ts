/**
 * Staff permission codes. Mirrors docs/SECURITY.md §3.1. The backend is the
 * source of truth and enforces every permission; the console only uses them
 * to decide what to render.
 */
export const PERMISSIONS = [
  "dashboard.read",
  "user.read",
  "user.manage",
  "lawyer.read",
  "lawyer.manage",
  "lawyer.verify",
  "catalog.manage",
  "booking.read",
  "booking.manage",
  "payment.read",
  "payment.manage",
  "refund.read",
  "refund.create",
  "refund.create.unlimited",
  "payout.read",
  "payout.manage",
  "review.moderate",
  "document.read_private",
  "conversation.read_private",
  "notification.manage",
  "support.read",
  "support.manage",
  "report.read",
  "settings.read",
  "settings.update",
  "settings.financial.update",
  "audit_log.read",
  "admin_user.manage",
  "role.manage",
] as const;

export type Permission = (typeof PERMISSIONS)[number];

export const STAFF_ROLES = ["SUPER_ADMIN", "ADMIN", "SUPPORT"] as const;
export type StaffRole = (typeof STAFF_ROLES)[number];

export function isPermission(value: string): value is Permission {
  return (PERMISSIONS as readonly string[]).includes(value);
}

/** Anything that carries a permission list (the admin session). */
export interface PermissionHolder {
  permissions: readonly Permission[];
}

export function hasPermission(holder: PermissionHolder | null, permission: Permission): boolean {
  return holder !== null && holder.permissions.includes(permission);
}
