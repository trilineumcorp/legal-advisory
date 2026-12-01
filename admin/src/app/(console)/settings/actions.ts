"use server";

import { adminSend } from "@/lib/api/admin";
import { requirePermission } from "@/lib/auth/dal";
import { field, settle, type ActionState } from "@/lib/console/action";

const KEY = /^[a-z][a-z0-9_]*(\.[a-z][a-z0-9_]*)*$/;

/**
 * Changes a setting. Which permission it needs (settings.update or, for
 * financial settings, settings.financial.update) and whether the value is
 * allowed are decided by the API; the version stops two people overwriting
 * each other.
 */
export async function updateSetting(
  key: string,
  version: number,
  _: ActionState,
  form: FormData,
): Promise<ActionState> {
  await requirePermission("settings.read");
  if (!KEY.test(key) || !Number.isInteger(version))
    return { ok: false, error: "This setting could not be found." };
  const raw = field(form, "value");
  if (!/^\d{1,6}$/.test(raw))
    return { ok: false, error: "Enter a whole number.", fields: { value: "must be a whole number" } };
  const res = await adminSend("PUT", `/api/v1/admin/settings/${key}`, { value: Number(raw), version });
  return settle(res, "Setting saved. New bookings use it; existing bookings keep their prices.");
}
