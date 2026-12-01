import { humanize } from "./format";

/** Support tickets and disputes: codes, words and parsing for the console. */

export const TICKET_STATUSES = ["OPEN", "IN_PROGRESS", "WAITING_FOR_USER", "RESOLVED", "CLOSED"] as const;
export const TICKET_CATEGORIES = ["BOOKING", "PAYMENT", "REFUND", "LAWYER", "TECHNICAL", "OTHER"] as const;
export const TICKET_PRIORITIES = ["URGENT", "HIGH", "NORMAL", "LOW"] as const;
export const DISPUTE_STATUSES = ["OPEN", "UNDER_REVIEW", "RESOLVED", "WITHDRAWN"] as const;

const REASONS: Record<string, string> = {
  LAWYER_NO_SHOW: "Lawyer did not attend",
  CONSULTATION_NOT_DELIVERED: "Consultation not delivered",
  QUALITY: "Quality of advice",
  TECHNICAL_PROBLEM: "Technical problem",
  BILLING: "Billing",
  CONDUCT: "Conduct",
  OTHER: "Other",
};

/** A dispute reason in words. */
export function disputeReason(code: string): string {
  return REASONS[code] ?? humanize(code);
}

const OUTCOMES: Record<string, string> = {
  REFUND_FULL: "Full refund",
  REFUND_PARTIAL: "Partial refund",
  NO_REFUND: "No refund",
  FULL_REFUND: "Full refund",
  PARTIAL_REFUND: "Partial refund",
  OTHER: "Other",
};

/** A requested or decided outcome in words. */
export function outcomeLabel(code: string | null): string {
  return code ? (OUTCOMES[code] ?? humanize(code)) : "—";
}

export interface TimelineEntry {
  action: string;
  actor_name: string;
  actor_type: string;
  from: string | null;
  to: string | null;
}

/** One timeline entry as a sentence ("Asha changed the status from Open to Resolved"). */
export function describeEvent(e: TimelineEntry): string {
  const who = e.actor_name || (e.actor_type === "SYSTEM" ? "Legal Advisory" : humanize(e.actor_type));
  const from = humanize(e.from);
  const to = humanize(e.to);
  switch (e.action) {
    case "CREATED":
      return `${who} opened the ticket`;
    case "REPLIED":
      return `${who} replied`;
    case "NOTE_ADDED":
      return `${who} added an internal note`;
    case "FILE_ATTACHED":
      return `${who} attached ${e.to === "1" ? "a file" : `${e.to ?? "some"} files`}`;
    case "STATUS_CHANGED":
      return `${who} changed the status from ${from} to ${to}`;
    case "ASSIGNED":
      if (!e.to) return `${who} unassigned the ticket`;
      return e.from ? `${who} reassigned the ticket` : `${who} assigned the ticket`;
    case "PRIORITY_CHANGED":
      return `${who} changed the priority from ${from} to ${to}`;
    case "DISPUTE_OPENED":
      return `${who} opened a dispute: ${disputeReason(e.to ?? "")}`;
    case "DISPUTE_LAWYER_RESPONDED":
      return `The lawyer responded to the dispute`;
    case "DISPUTE_REVIEW_STARTED":
      return `${who} started reviewing the dispute`;
    case "DISPUTE_RESOLVED":
      return `${who} decided the dispute: ${outcomeLabel(e.to)}`;
    case "DISPUTE_WITHDRAWN":
      return `${who} withdrew the dispute`;
    default:
      return `${who}: ${humanize(e.action)}`;
  }
}

/**
 * Rupees as typed ("1,500", "1500.5") to paise, or null if it is not a
 * positive amount with at most two decimals.
 */
export function rupeesToPaise(input: string): number | null {
  const s = input.replaceAll(",", "").replace(/^₹/, "").trim();
  if (!/^\d{1,9}(\.\d{1,2})?$/.test(s)) return null;
  const [whole = "0", frac = ""] = s.split(".");
  const paise = Number(whole) * 100 + Number(frac.padEnd(2, "0"));
  return paise > 0 ? paise : null;
}

/** Files the API accepts on a ticket. */
export const ATTACHMENT_TYPES = ["application/pdf", "image/jpeg", "image/png"] as const;
export const MAX_ATTACHMENT_BYTES = 10 * 1024 * 1024;
export const MAX_FILES_PER_MESSAGE = 5;

/** Why a file cannot be attached, or null if it can. */
export function attachmentProblem(file: { name: string; size: number; type: string }): string | null {
  if (!(ATTACHMENT_TYPES as readonly string[]).includes(file.type))
    return `${file.name}: only PDF, JPEG or PNG files.`;
  if (file.size < 1 || file.size > MAX_ATTACHMENT_BYTES) return `${file.name}: files must be under 10 MB.`;
  return null;
}
