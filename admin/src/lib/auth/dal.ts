import "server-only";

import { redirect } from "next/navigation";

import { hasPermission, type Permission } from "@/lib/auth/permissions";
import { getSession, type AdminSession } from "@/lib/auth/session";

/**
 * Data Access Layer guards. Call these in every page, Server Action and Route
 * Handler that needs a session — layouts do not re-run on client navigation,
 * so a layout check alone is not sufficient.
 */
export async function requireSession(): Promise<AdminSession> {
  const session = await getSession();
  if (!session) redirect("/login");
  return session;
}

export async function requirePermission(permission: Permission): Promise<AdminSession> {
  const session = await requireSession();
  if (!hasPermission(session, permission)) redirect("/forbidden");
  return session;
}
