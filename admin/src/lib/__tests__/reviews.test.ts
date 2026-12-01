import { describe, expect, it } from "vitest";

import { toBackendAdminPath } from "@/lib/api/bff-path";
import {
  isReviewId,
  moderationActions,
  reasonError,
  reviewDetailSchema,
  reviewFilter,
  reviewListPath,
  reviewPageSchema,
} from "@/lib/reviews/types";

const ID = "01890a5d-ac96-774b-bcce-b302099a8057";

const review = {
  id: ID,
  booking_id: ID,
  booking_reference: "BK-1",
  lawyer_id: ID,
  lawyer_name: "Example Advocate",
  client_id: ID,
  client_name: "Example Client",
  rating: 2,
  professionalism: 3,
  communication: 2,
  timeliness: 1,
  comment: null,
  status: "HIDDEN_PENDING_REVIEW",
  moderation_reason: null,
  moderated_at: null,
  open_reports: 3,
  created_at: "2026-11-01T10:00:00Z",
  edited_at: null,
};

describe("review moderation", () => {
  it("treats unknown filters as the queue", () => {
    expect(reviewFilter("HIDDEN")).toBe("HIDDEN");
    expect(reviewFilter("x' OR 1=1")).toBe("QUEUE");
    expect(reviewFilter(["HIDDEN"])).toBe("QUEUE");
    expect(reviewFilter(undefined)).toBe("QUEUE");
  });

  it("encodes the cursor", () => {
    expect(reviewListPath("ALL")).toBe("/api/v1/admin/reviews?status=ALL&limit=20");
    expect(reviewListPath("ALL", "a&b=c")).toBe("/api/v1/admin/reviews?status=ALL&limit=20&cursor=a%26b%3Dc");
  });

  it("only accepts IDs that are safe in a path", () => {
    expect(isReviewId(ID)).toBe(true);
    expect(isReviewId("../../me")).toBe(false);
    expect(isReviewId(`${ID}/x`)).toBe(false);
  });

  it("offers only decisions that make sense", () => {
    expect(moderationActions("VISIBLE", 0)).toEqual(["HIDE"]);
    expect(moderationActions("VISIBLE", 1)).toEqual(["HIDE", "RESTORE"]);
    expect(moderationActions("HIDDEN_PENDING_REVIEW", 3)).toEqual(["HIDE", "RESTORE"]);
    expect(moderationActions("HIDDEN", 0)).toEqual(["RESTORE"]);
    expect(moderationActions("DELETED", 0)).toEqual([]);
  });

  it("requires a reason", () => {
    expect(reasonError("  no ")).not.toBeNull();
    expect(reasonError("x".repeat(1001))).not.toBeNull();
    expect(reasonError("Breaks the review policy")).toBeNull();
  });

  it("parses the API's shapes", () => {
    expect(reviewPageSchema.safeParse({ items: [review], next_cursor: null }).success).toBe(true);
    const detail = {
      ...review,
      reports: [
        {
          id: ID,
          reporter_id: ID,
          reason_code: "SPAM",
          details: null,
          status: "OPEN",
          created_at: "2026-11-01T10:00:00Z",
        },
      ],
      evidence: {
        booking_completed_at: null,
        client_attended: false,
        client_seconds: 0,
        reviews_by_client_of_lawyer: 1,
      },
    };
    expect(reviewDetailSchema.safeParse(detail).success).toBe(true);
    expect(reviewDetailSchema.safeParse(review).success).toBe(false);
  });

  it("is reachable through the BFF", () => {
    expect(toBackendAdminPath(["reviews", ID, "moderate"])).toBe(`/api/v1/admin/reviews/${ID}/moderate`);
  });
});
