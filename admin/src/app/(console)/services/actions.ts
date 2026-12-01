"use server";

import { adminSend } from "@/lib/api/admin";
import { requirePermission } from "@/lib/auth/dal";
import { badId, field, isUuid, settle, type ActionState } from "@/lib/console/action";

const MODES = ["VIDEO", "AUDIO", "CHAT", "IN_PERSON"];
const DURATIONS = [15, 30, 45, 60, 90, 120];

/** Rupees as typed, to paise. */
function paise(value: string): number {
  const n = Number.parseFloat(value);
  return Number.isFinite(n) ? Math.round(n * 100) : 0;
}

export async function createService(_: ActionState, form: FormData): Promise<ActionState> {
  await requirePermission("catalog.manage");
  const category = field(form, "category_id");
  if (!isUuid(category)) return { ok: false, error: "Choose a category." };
  return settle(
    await adminSend("POST", "/api/v1/admin/services", {
      category_id: category,
      name: field(form, "name"),
      description: field(form, "description") || undefined,
      allowed_modes: MODES.filter((m) => form.get(`mode_${m}`) === "on"),
      allowed_durations: DURATIONS.filter((d) => form.get(`duration_${d}`) === "on"),
      min_price_amount: paise(field(form, "min_price")),
      max_price_amount: paise(field(form, "max_price")),
      sort_order: Number.parseInt(field(form, "sort_order") || "0", 10) || 0,
    }),
    "Service created.",
  );
}

export async function deactivateService(id: string, _: ActionState, form: FormData): Promise<ActionState> {
  await requirePermission("catalog.manage");
  if (!isUuid(id)) return badId;
  return settle(
    await adminSend("POST", `/api/v1/admin/services/${id}/deactivate`, {
      reason: field(form, "reason"),
      retire_lawyer_services: form.get("retire_lawyer_services") === "on",
    }),
    "Service deactivated.",
  );
}

export async function activateService(id: string, _: ActionState, form: FormData): Promise<ActionState> {
  await requirePermission("catalog.manage");
  if (!isUuid(id)) return badId;
  return settle(
    await adminSend("POST", `/api/v1/admin/services/${id}/activate`, { reason: field(form, "reason") }),
    "Service activated.",
  );
}
