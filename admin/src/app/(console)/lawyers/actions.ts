"use server";

import { adminSend } from "@/lib/api/admin";
import { requirePermission } from "@/lib/auth/dal";
import { badId, field, isUuid, settle, type ActionState } from "@/lib/console/action";

function upcoming(data: unknown): number {
  if (
    data &&
    typeof data === "object" &&
    "upcoming_bookings" in data &&
    typeof data.upcoming_bookings === "number"
  ) {
    return data.upcoming_bookings;
  }
  return 0;
}

/**
 * Suspends a lawyer or applicant. The API checks lawyer.manage (and
 * lawyer.verify when an open review is closed) and records who, when, the
 * previous and new status and the reason.
 */
export async function suspendLawyer(id: string, _: ActionState, form: FormData): Promise<ActionState> {
  await requirePermission("lawyer.manage");
  if (!isUuid(id)) return badId;
  const res = await adminSend("POST", `/api/v1/admin/lawyers/${id}/suspend`, {
    reason: field(form, "reason"),
  });
  const state = settle(res, "Suspended. The lawyer cannot be found or booked.");
  const n = res.ok ? upcoming(res.data) : 0;
  if (n > 0) {
    state.message = `Suspended. ${n} upcoming consultation${n === 1 ? " was" : "s were"} kept; review them in Bookings.`;
  }
  return state;
}

export async function reinstateLawyer(id: string, _: ActionState, form: FormData): Promise<ActionState> {
  await requirePermission("lawyer.manage");
  if (!isUuid(id)) return badId;
  const res = await adminSend("POST", `/api/v1/admin/lawyers/${id}/reinstate`, {
    reason: field(form, "reason"),
  });
  return settle(res, "Reinstated.");
}
