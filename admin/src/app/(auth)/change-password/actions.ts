"use server";

import { redirect } from "next/navigation";

import { adminSend } from "@/lib/api/admin";
import { requireSession } from "@/lib/auth/dal";
import { clearSession } from "@/lib/auth/tokens";
import { rawField } from "@/lib/console/action";

export type ChangeState = { error?: string; fields?: Record<string, string> };

/** Changes the password; the API ends every session, so sign in again. */
export async function changePassword(_: ChangeState, form: FormData): Promise<ChangeState> {
  await requireSession();
  const current = rawField(form, "current_password");
  const next = rawField(form, "new_password");
  if (next !== rawField(form, "confirm_password")) {
    return { fields: { confirm_password: "does not match the new password" } };
  }
  const res = await adminSend("POST", "/api/v1/auth/staff/password", {
    current_password: current,
    new_password: next,
  });
  if (!res.ok) return { error: res.message, fields: res.fields };
  await clearSession();
  redirect("/login?changed=1");
}
