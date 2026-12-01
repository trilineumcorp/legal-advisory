"use server";

import { adminSend } from "@/lib/api/admin";
import { requirePermission } from "@/lib/auth/dal";
import { badId, field, isUuid, settle, type ActionState } from "@/lib/console/action";

async function setStatus(
  id: string,
  action: "suspend" | "reinstate",
  form: FormData,
  done: string,
): Promise<ActionState> {
  await requirePermission("user.manage");
  if (!isUuid(id)) return badId;
  const res = await adminSend("POST", `/api/v1/admin/users/${id}/${action}`, {
    reason: field(form, "reason"),
  });
  return settle(res, done);
}

export async function suspendUser(id: string, _: ActionState, form: FormData): Promise<ActionState> {
  return setStatus(id, "suspend", form, "Account suspended and signed out.");
}

export async function reinstateUser(id: string, _: ActionState, form: FormData): Promise<ActionState> {
  return setStatus(id, "reinstate", form, "Account reinstated.");
}
