"use server";

import { adminSend } from "@/lib/api/admin";
import { requirePermission } from "@/lib/auth/dal";
import { badId, field, isUuid, settle, type ActionState } from "@/lib/console/action";
import {
  attachmentProblem,
  MAX_FILES_PER_MESSAGE,
  rupeesToPaise,
  TICKET_PRIORITIES,
  TICKET_STATUSES,
} from "@/lib/console/support";

/**
 * Support and dispute actions. Each checks the console permission for the
 * page, then calls the API, which authorizes the action again, records it in
 * the ticket's timeline and the audit log.
 */

const REPLY_STATUSES = new Set(["OPEN", "IN_PROGRESS", "WAITING_FOR_USER", "RESOLVED"]);

function obj(v: unknown): Record<string, unknown> {
  return v && typeof v === "object" ? (v as Record<string, unknown>) : {};
}

/**
 * Uploads one file to a ticket: the API issues a presigned PUT, this server
 * sends the bytes to storage, and the API checks and records the file.
 * Returns the document ID or an error message.
 */
async function uploadFile(ticketId: string, file: File): Promise<{ id: string } | { error: string }> {
  const start = await adminSend("POST", `/api/v1/admin/support/tickets/${ticketId}/attachments/upload-url`, {
    content_type: file.type,
    size_bytes: file.size,
    filename: file.name,
  });
  if (!start.ok) return { error: `${file.name}: ${start.message}` };
  const data = obj(start.data);
  const id = typeof data.document_id === "string" ? data.document_id : "";
  const upload = obj(data.upload);
  const url = typeof upload.url === "string" ? upload.url : "";
  if (!isUuid(id) || !/^https?:\/\//.test(url)) return { error: `${file.name}: the upload could not start.` };
  const headers: Record<string, string> = {};
  for (const [k, v] of Object.entries(obj(upload.headers))) if (typeof v === "string") headers[k] = v;
  try {
    const put = await fetch(url, {
      method: typeof upload.method === "string" ? upload.method : "PUT",
      headers,
      body: await file.arrayBuffer(),
      cache: "no-store",
    });
    if (!put.ok) return { error: `${file.name}: the upload failed.` };
  } catch {
    return { error: `${file.name}: storage is not reachable.` };
  }
  const done = await adminSend(
    "POST",
    `/api/v1/admin/support/tickets/${ticketId}/attachments/${id}/complete`,
  );
  if (!done.ok) return { error: `${file.name}: ${done.message}` };
  return { id };
}

export async function replyToTicket(id: string, _: ActionState, form: FormData): Promise<ActionState> {
  await requirePermission("support.manage");
  if (!isUuid(id)) return badId;
  const internal = field(form, "internal") === "on";
  const status = field(form, "status");
  if (status && !REPLY_STATUSES.has(status)) return { ok: false, error: "Choose a valid status." };
  const files = form.getAll("files").filter((f): f is File => f instanceof File && f.size > 0);
  if (files.length > MAX_FILES_PER_MESSAGE)
    return { ok: false, error: "Attach at most 5 files to one message." };
  for (const f of files) {
    const problem = attachmentProblem(f);
    if (problem) return { ok: false, error: problem };
  }
  const body = field(form, "body");
  if (!body && files.length === 0) return { ok: false, error: "Write a message or attach a file." };
  const ids: string[] = [];
  for (const f of files) {
    const r = await uploadFile(id, f);
    if ("error" in r) return { ok: false, error: r.error };
    ids.push(r.id);
  }
  const res = await adminSend("POST", `/api/v1/admin/support/tickets/${id}/messages`, {
    body,
    internal,
    document_ids: ids,
    ...(status && !internal ? { status } : {}),
  });
  return settle(res, internal ? "Internal note added." : "Reply sent. The requester has been notified.");
}

export async function setTicketStatus(id: string, _: ActionState, form: FormData): Promise<ActionState> {
  await requirePermission("support.manage");
  if (!isUuid(id)) return badId;
  const status = field(form, "status");
  if (!(TICKET_STATUSES as readonly string[]).includes(status))
    return { ok: false, error: "Choose a status." };
  return settle(
    await adminSend("POST", `/api/v1/admin/support/tickets/${id}/status`, { status }),
    "Status changed.",
  );
}

export async function assignTicket(id: string, _: ActionState, form: FormData): Promise<ActionState> {
  await requirePermission("support.manage");
  if (!isUuid(id)) return badId;
  const assignee = field(form, "assignee_id");
  if (assignee && !isUuid(assignee)) return { ok: false, error: "Choose a staff member." };
  return settle(
    await adminSend("POST", `/api/v1/admin/support/tickets/${id}/assign`, { assignee_id: assignee || null }),
    assignee ? "Assigned." : "Unassigned.",
  );
}

export async function setTicketPriority(id: string, _: ActionState, form: FormData): Promise<ActionState> {
  await requirePermission("support.manage");
  if (!isUuid(id)) return badId;
  const priority = field(form, "priority");
  if (!(TICKET_PRIORITIES as readonly string[]).includes(priority))
    return { ok: false, error: "Choose a priority." };
  return settle(
    await adminSend("POST", `/api/v1/admin/support/tickets/${id}/priority`, { priority }),
    "Priority changed.",
  );
}

/** A short-lived link to a ticket attachment (the API logs who opened it). */
export async function attachmentLink(ticketId: string, documentId: string): Promise<ActionState> {
  await requirePermission("support.read");
  if (!isUuid(ticketId) || !isUuid(documentId)) return badId;
  const res = await adminSend(
    "GET",
    `/api/v1/admin/support/tickets/${ticketId}/attachments/${documentId}/download-url`,
  );
  if (!res.ok) return { ok: false, error: res.message };
  const url = obj(res.data).url;
  return typeof url === "string" && /^https?:\/\//.test(url)
    ? { ok: true, message: url }
    : { ok: false, error: "No link was returned." };
}

export async function startDisputeReview(disputeId: string, _: ActionState): Promise<ActionState> {
  await requirePermission("support.manage");
  if (!isUuid(disputeId)) return badId;
  return settle(
    await adminSend("POST", `/api/v1/admin/disputes/${disputeId}/review`),
    "Review started. The ticket is assigned to you.",
  );
}

export async function resolveDispute(
  disputeId: string,
  _: ActionState,
  form: FormData,
): Promise<ActionState> {
  await requirePermission("support.manage");
  if (!isUuid(disputeId)) return badId;
  const outcome = field(form, "outcome");
  if (!["REFUND_FULL", "REFUND_PARTIAL", "NO_REFUND"].includes(outcome))
    return { ok: false, error: "Choose an outcome." };
  let refund = 0;
  if (outcome === "REFUND_PARTIAL") {
    const paise = rupeesToPaise(field(form, "amount"));
    if (paise === null)
      return { ok: false, error: "Enter the refund in rupees.", fields: { amount: "is not an amount" } };
    refund = paise;
  }
  return settle(
    await adminSend("POST", `/api/v1/admin/disputes/${disputeId}/resolve`, {
      outcome,
      refund_amount: refund,
      resolution: field(form, "resolution"),
    }),
    outcome === "NO_REFUND" ? "Dispute decided." : "Dispute decided. The refund will be paid to the client.",
  );
}
