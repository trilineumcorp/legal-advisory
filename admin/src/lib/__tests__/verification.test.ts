import { describe, expect, it } from "vitest";

import {
  eventLabel,
  reinstateOutcome,
  reviewActions,
  weekdayName,
  yearsSince,
  type ReviewContext,
} from "@/lib/console/verification";

const base: ReviewContext = {
  attemptStatus: "SUBMITTED",
  profileStatus: "SUBMITTED",
  assignedToMe: false,
  unassigned: true,
  superAdmin: false,
  canVerify: true,
  canManage: true,
};

describe("reviewActions", () => {
  it("offers to start a submitted review", () => {
    const a = reviewActions(base);
    expect(a.startReview).toBe(true);
    expect(a.decide).toBe(false);
    expect(a.suspend).toBe(true);
    expect(a.suspendClosesReview).toBe(true);
    expect(a.reinstate).toBe(false);
  });

  it("lets only the reviewer or a super admin decide", () => {
    const review = {
      ...base,
      attemptStatus: "UNDER_REVIEW",
      profileStatus: "UNDER_REVIEW",
      unassigned: false,
    };
    expect(reviewActions({ ...review, assignedToMe: true }).decide).toBe(true);
    expect(reviewActions({ ...review, superAdmin: true }).decide).toBe(true);
    const other = reviewActions(review);
    expect(other.decide).toBe(false);
    expect(other.decidedElsewhere).toBe(true);
    expect(reviewActions({ ...review, assignedToMe: true, canVerify: false }).decide).toBe(false);
  });

  it("does not offer decisions on an old attempt", () => {
    // The attempt was decided; the lawyer has since resubmitted.
    const a = reviewActions({ ...base, attemptStatus: "REJECTED", profileStatus: "SUBMITTED" });
    expect(a.startReview).toBe(false);
    expect(a.decide).toBe(false);
  });

  it("suspends approved lawyers and applicants, and reinstates the suspended", () => {
    expect(reviewActions({ ...base, attemptStatus: "APPROVED", profileStatus: "APPROVED" })).toMatchObject({
      suspend: true,
      suspendClosesReview: false,
      reinstate: false,
    });
    expect(reviewActions({ ...base, attemptStatus: "REJECTED", profileStatus: "SUSPENDED" })).toMatchObject({
      suspend: false,
      reinstate: true,
    });
    expect(reviewActions({ ...base, profileStatus: "DRAFT" }).suspend).toBe(false);
    // Closing an open review needs lawyer.verify as well.
    expect(reviewActions({ ...base, canVerify: false }).suspend).toBe(false);
    expect(reviewActions({ ...base, profileStatus: "REJECTED", canVerify: false }).suspend).toBe(true);
    expect(reviewActions({ ...base, profileStatus: "APPROVED", canManage: false }).suspend).toBe(false);
  });
});

describe("labels", () => {
  it("describes events, outcomes and days", () => {
    expect(eventLabel("MORE_INFORMATION_REQUESTED")).toBe("More information requested");
    expect(eventLabel("SOMETHING_NEW")).toBe("Something new");
    expect(reinstateOutcome("APPROVED")).toContain("bookable");
    expect(reinstateOutcome("REJECTED")).toContain("resubmit");
    expect(weekdayName(1)).toBe("Monday");
    expect(weekdayName(7)).toBe("Sunday");
  });

  it("counts whole years since a date", () => {
    const now = new Date("2026-11-18T00:00:00Z");
    expect(yearsSince("2015-07-01", now)).toBe(11);
    expect(yearsSince("2015-12-01", now)).toBe(10);
    expect(yearsSince(null, now)).toBeNull();
    expect(yearsSince("not a date", now)).toBeNull();
  });
});
