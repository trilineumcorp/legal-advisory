"use server";

import { adminSend } from "@/lib/api/admin";
import { requirePermission } from "@/lib/auth/dal";
import { badId, field, isUuid, settle, type ActionState } from "@/lib/console/action";

/** The checklist a reviewer confirms to approve (lawyers.ReviewChecklist). */
const CHECKLIST = [
  "identity_matches_documents",
  "enrolment_verified_with_bar_council",
  "documents_legible_and_valid",
  "profile_content_appropriate",
] as const;

function notes(form: FormData): string | undefined {
  return field(form, "internal_notes") || undefined;
}

export async function startReview(id: string, _: ActionState): Promise<ActionState> {
  await requirePermission("lawyer.verify");
  if (!isUuid(id)) return badId;
  return settle(
    await adminSend("POST", `/api/v1/admin/verifications/${id}/start-review`),
    "Review started. It is assigned to you.",
  );
}

export async function approve(id: string, _: ActionState, form: FormData): Promise<ActionState> {
  await requirePermission("lawyer.verify");
  if (!isUuid(id)) return badId;
  const checklist = Object.fromEntries(CHECKLIST.map((k) => [k, form.get(k) === "on"]));
  return settle(
    await adminSend("POST", `/api/v1/admin/verifications/${id}/approve`, {
      checklist,
      internal_notes: notes(form),
    }),
    "Approved. The lawyer can now take bookings.",
  );
}

export async function requestInformation(id: string, _: ActionState, form: FormData): Promise<ActionState> {
  await requirePermission("lawyer.verify");
  if (!isUuid(id)) return badId;
  return settle(
    await adminSend("POST", `/api/v1/admin/verifications/${id}/request-information`, {
      reason: field(form, "reason"),
      internal_notes: notes(form),
    }),
    "The lawyer has been asked for more information.",
  );
}

export async function reject(id: string, _: ActionState, form: FormData): Promise<ActionState> {
  await requirePermission("lawyer.verify");
  if (!isUuid(id)) return badId;
  return settle(
    await adminSend("POST", `/api/v1/admin/verifications/${id}/reject`, {
      reason: field(form, "reason"),
      internal_notes: notes(form),
    }),
    "Verification rejected.",
  );
}

/** A short-lived link to a verification document; the reason is audited. */
export async function documentLink(
  lawyerId: string,
  documentId: string,
  _: ActionState,
  form: FormData,
): Promise<ActionState> {
  await requirePermission("lawyer.verify");
  if (!isUuid(lawyerId) || !isUuid(documentId)) return badId;
  const res = await adminSend("POST", `/api/v1/admin/lawyers/${lawyerId}/documents/${documentId}/view-url`, {
    reason: field(form, "reason"),
  });
  if (!res.ok) return { ok: false, error: res.message };
  const url = res.data && typeof res.data === "object" && "url" in res.data ? String(res.data.url) : "";
  return url.startsWith("https://") || url.startsWith("http://")
    ? { ok: true, message: url }
    : { ok: false, error: "No link was returned." };
}
