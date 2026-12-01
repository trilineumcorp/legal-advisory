import "server-only";

import { cookies } from "next/headers";
import { cache } from "react";
import { z } from "zod";

import { backendFetch } from "@/lib/api/backend";
import { parseSuccess } from "@/lib/api/envelope";
import { sessionCookieNames } from "@/lib/auth/cookies";
import { isPermission, STAFF_ROLES, type Permission, type StaffRole } from "@/lib/auth/permissions";
import { serverEnv } from "@/lib/env";

/** The narrow view of the signed-in staff member used by the console. */
export interface AdminSession {
  userId: string;
  fullName: string;
  email: string;
  roles: StaffRole[];
  permissions: Permission[];
  /** The account still has its temporary password. */
  passwordChangeRequired: boolean;
}

const adminMeSchema = z.object({
  id: z.string().min(1),
  full_name: z.string(),
  email: z.string(),
  roles: z.array(z.string()),
  permissions: z.array(z.string()),
  password_change_required: z.boolean().default(false),
});

/**
 * Resolves the current staff session from the access-token cookie by asking
 * the backend (`GET /api/v1/admin/me`). The backend validates the token, MFA state
 * and account status; nothing is trusted from the cookie itself.
 *
 * Returns null when there is no valid session. Memoised per render pass.
 */
export const getSession = cache(async (): Promise<AdminSession | null> => {
  const env = serverEnv();
  const token = (await cookies()).get(sessionCookieNames(env.secureCookies).access)?.value;
  if (!token) return null;

  let res: Response;
  try {
    res = await backendFetch("/api/v1/admin/me", { token });
  } catch {
    return null;
  }
  if (!res.ok) return null;

  // The API wraps data in the standard envelope: { success: true, data: {...} }.
  const me = parseSuccess(adminMeSchema, await res.json().catch(() => null));
  if (!me) return null;

  const roles = me.roles.filter((r): r is StaffRole => (STAFF_ROLES as readonly string[]).includes(r));
  if (roles.length === 0) return null; // not a staff account

  return {
    userId: me.id,
    fullName: me.full_name,
    email: me.email,
    roles,
    permissions: me.permissions.filter(isPermission),
    passwordChangeRequired: me.password_change_required,
  };
});
