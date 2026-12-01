import { z } from "zod";

/** Moderation views of `GET /api/v1/admin/reviews` (backend/api/openapi.yaml). */
const adminReview = z.object({
  id: z.string().min(1),
  booking_id: z.string(),
  booking_reference: z.string(),
  lawyer_id: z.string(),
  lawyer_name: z.string(),
  client_id: z.string(),
  client_name: z.string(),
  rating: z.number(),
  professionalism: z.number(),
  communication: z.number(),
  timeliness: z.number(),
  comment: z.string().nullable(),
  status: z.string(),
  moderation_reason: z.string().nullable(),
  moderated_at: z.string().nullable(),
  open_reports: z.number(),
  created_at: z.string(),
  edited_at: z.string().nullable(),
});

export type AdminReview = z.output<typeof adminReview>;

export const reviewPageSchema = z.object({
  items: z.array(adminReview),
  next_cursor: z.string().nullable(),
});

export const reviewDetailSchema = adminReview.extend({
  reports: z.array(
    z.object({
      id: z.string(),
      reporter_id: z.string(),
      reason_code: z.string(),
      details: z.string().nullable(),
      status: z.string(),
      created_at: z.string(),
    }),
  ),
  evidence: z.object({
    booking_completed_at: z.string().nullable(),
    client_attended: z.boolean(),
    client_seconds: z.number(),
    reviews_by_client_of_lawyer: z.number(),
  }),
});

export type AdminReviewDetail = z.output<typeof reviewDetailSchema>;

export const REVIEW_FILTERS = [
  { key: "QUEUE", label: "Queue" },
  { key: "VISIBLE", label: "Visible" },
  { key: "HIDDEN", label: "Hidden" },
  { key: "ALL", label: "All" },
] as const;

export type ReviewFilter = (typeof REVIEW_FILTERS)[number]["key"];

/** Reads the filter from an untrusted query value; anything unknown is the queue. */
export function reviewFilter(value: unknown): ReviewFilter {
  return REVIEW_FILTERS.find((f) => f.key === value)?.key ?? "QUEUE";
}

/** The API path of a page of reviews. */
export function reviewListPath(filter: ReviewFilter, cursor?: string): string {
  const q = new URLSearchParams({ status: filter, limit: "20" });
  if (cursor) q.set("cursor", cursor);
  return `/api/v1/admin/reviews?${q.toString()}`;
}

/** Whether a string is shaped like a review ID, so it can be put in a path. */
export function isReviewId(value: string): boolean {
  return /^[0-9a-fA-F-]{36}$/.test(value);
}

const STATUS_LABELS: Record<string, string> = {
  VISIBLE: "Visible",
  HIDDEN_PENDING_REVIEW: "Hidden, awaiting decision",
  HIDDEN: "Hidden",
  DELETED: "Deleted",
};

export function reviewStatusLabel(status: string): string {
  return STATUS_LABELS[status] ?? status;
}

/** What can be decided on a review in this state. */
export function moderationActions(status: string, openReports: number): ("HIDE" | "RESTORE")[] {
  switch (status) {
    case "VISIBLE":
      return openReports > 0 ? ["HIDE", "RESTORE"] : ["HIDE"];
    case "HIDDEN_PENDING_REVIEW":
      return ["HIDE", "RESTORE"];
    case "HIDDEN":
      return ["RESTORE"];
    default:
      return [];
  }
}

export { reasonError } from "./reason";
