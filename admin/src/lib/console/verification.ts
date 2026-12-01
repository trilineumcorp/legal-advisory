import { humanize } from "./format";

/**
 * Which verification actions to offer. This only decides which buttons the
 * page shows; the API checks the permission, the status and the reviewer
 * again on every call, whatever this says.
 */

/** Statuses a lawyer can be suspended from (the API's list). */
export const SUSPENDABLE = [
  "APPROVED",
  "SUBMITTED",
  "UNDER_REVIEW",
  "MORE_INFORMATION_REQUIRED",
  "REJECTED",
] as const;

/** Statuses where suspending also closes the open review. */
const OPEN_REVIEW = new Set(["SUBMITTED", "UNDER_REVIEW"]);

export interface ReviewContext {
  /** This attempt's status. */
  attemptStatus: string;
  /** The lawyer's current status. */
  profileStatus: string;
  /** Whether the viewer is this attempt's reviewer. */
  assignedToMe: boolean;
  /** The reviewer field is empty. */
  unassigned: boolean;
  superAdmin: boolean;
  canVerify: boolean;
  canManage: boolean;
}

export interface ReviewActions {
  startReview: boolean;
  /** Approve, request more information, reject. */
  decide: boolean;
  /** The attempt is being decided by someone else. */
  decidedElsewhere: boolean;
  suspend: boolean;
  /** Suspending now closes this lawyer's open review as rejected. */
  suspendClosesReview: boolean;
  reinstate: boolean;
}

export function reviewActions(c: ReviewContext): ReviewActions {
  const underReview = c.attemptStatus === "UNDER_REVIEW" && c.profileStatus === "UNDER_REVIEW";
  const decide = c.canVerify && underReview && (c.assignedToMe || c.superAdmin);
  const closes = OPEN_REVIEW.has(c.profileStatus);
  return {
    startReview: c.canVerify && c.attemptStatus === "SUBMITTED" && c.profileStatus === "SUBMITTED",
    decide,
    decidedElsewhere: underReview && !decide && !c.unassigned,
    suspend:
      c.canManage && (SUSPENDABLE as readonly string[]).includes(c.profileStatus) && (!closes || c.canVerify),
    suspendClosesReview: closes,
    reinstate: c.canManage && c.profileStatus === "SUSPENDED",
  };
}

const EVENT_LABELS: Record<string, string> = {
  SUBMITTED: "Application submitted",
  REVIEW_STARTED: "Review started",
  APPROVED: "Approved",
  MORE_INFORMATION_REQUESTED: "More information requested",
  REJECTED: "Rejected",
  SUSPENDED: "Suspended",
  REINSTATED: "Reinstated",
};

/** A status history action in words. */
export function eventLabel(action: string): string {
  return EVENT_LABELS[action] ?? humanize(action);
}

/** What reinstating a suspended lawyer leads to. */
export function reinstateOutcome(suspendedFrom: string | null): string {
  switch (suspendedFrom) {
    case "APPROVED":
      return "They become visible and bookable again.";
    case "MORE_INFORMATION_REQUIRED":
      return "They return to “more information required” and can update and resubmit their application.";
    case "REJECTED":
      return "They return to “rejected” and can correct and resubmit their application.";
    default:
      return "They return to the status they had before the suspension.";
  }
}

const WEEKDAYS = ["", "Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday", "Sunday"];

/** ISO weekday (1 = Monday) in words. */
export function weekdayName(n: number): string {
  return WEEKDAYS[n] ?? `Day ${n}`;
}

/** The approval checklist, in the API's order (lawyers.ReviewChecklist). */
export const CHECKLIST: readonly (readonly [string, string])[] = [
  ["identity_matches_documents", "The identity matches the documents"],
  ["enrolment_verified_with_bar_council", "The enrolment was verified with the Bar Council"],
  ["documents_legible_and_valid", "The documents are legible and valid"],
  ["profile_content_appropriate", "The profile content is appropriate"],
];

/** Whole years between an ISO date and now (enrolment seniority). */
export function yearsSince(iso: string | null, now: Date): number | null {
  if (!iso) return null;
  const d = new Date(iso);
  if (Number.isNaN(d.getTime())) return null;
  let years = now.getUTCFullYear() - d.getUTCFullYear();
  const beforeAnniversary =
    now.getUTCMonth() < d.getUTCMonth() ||
    (now.getUTCMonth() === d.getUTCMonth() && now.getUTCDate() < d.getUTCDate());
  if (beforeAnniversary) years -= 1;
  return Math.max(0, years);
}
