"use server";

import { refresh } from "next/cache";

import { adminSend } from "@/lib/api/admin";
import { requirePermission } from "@/lib/auth/dal";
import { badId, field, isUuid, settle, type ActionState } from "@/lib/console/action";

/** Staff management. Every call is authorized by the API (admin_user.manage); these only prepare the request. */

const ROLE = /^[A-Z][A-Z_]{1,49}$/;

function roles(form: FormData): string[] {
  return form
    .getAll("roles")
    .filter((r): r is string => typeof r === "string" && ROLE.test(r))
    .slice(0, 3);
}

export type CreateStaffState = ActionState & { password?: string; email?: string };

/**
 * Creates a staff account. The temporary password goes back to this form only
 * (never into the page or a log) and is shown once.
 */
export async function createStaff(_: CreateStaffState, form: FormData): Promise<CreateStaffState> {
  await requirePermission("admin_user.manage");
  const chosen = roles(form);
  if (chosen.length === 0)
    return { ok: false, error: "Choose at least one role.", fields: { roles: "choose one to three" } };
  const res = await adminSend("POST", "/api/v1/admin/staff", {
    email: field(form, "email"),
    full_name: field(form, "full_name"),
    roles: chosen,
  });
  if (!res.ok) return { ok: false, error: res.message, fields: res.fields };
  const data = res.data as { email?: unknown; temporary_password?: unknown } | null;
  refresh();
  return {
    ok: true,
    message: "Staff account created.",
    email: typeof data?.email === "string" ? data.email : undefined,
    password: typeof data?.temporary_password === "string" ? data.temporary_password : undefined,
  };
}

export async function setStaffRoles(id: string, _: ActionState, form: FormData): Promise<ActionState> {
  await requirePermission("admin_user.manage");
  if (!isUuid(id)) return badId;
  const chosen = roles(form);
  if (chosen.length === 0) return { ok: false, error: "Choose at least one role." };
  return settle(
    await adminSend("PUT", `/api/v1/admin/staff/${id}/roles`, { roles: chosen }),
    "Roles updated.",
  );
}

async function withReason(
  id: string,
  action: "deactivate" | "reactivate" | "reset-mfa",
  form: FormData,
  done: string,
) {
  await requirePermission("admin_user.manage");
  if (!isUuid(id)) return badId;
  return settle(
    await adminSend("POST", `/api/v1/admin/staff/${id}/${action}`, { reason: field(form, "reason") }),
    done,
  );
}

export async function deactivateStaff(id: string, _: ActionState, form: FormData): Promise<ActionState> {
  return withReason(id, "deactivate", form, "Account deactivated and signed out.");
}

export async function reactivateStaff(id: string, _: ActionState, form: FormData): Promise<ActionState> {
  return withReason(id, "reactivate", form, "Account reactivated.");
}

export async function resetStaffMfa(id: string, _: ActionState, form: FormData): Promise<ActionState> {
  return withReason(id, "reset-mfa", form, "Authenticator reset. They set up a new one at next sign-in.");
}
