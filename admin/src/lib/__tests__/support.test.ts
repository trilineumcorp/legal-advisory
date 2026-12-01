import { describe, expect, it } from "vitest";

import {
  attachmentProblem,
  describeEvent,
  disputeReason,
  outcomeLabel,
  rupeesToPaise,
} from "@/lib/console/support";

const ev = (action: string, from: string | null = null, to: string | null = null, actor_type = "STAFF") => ({
  action,
  from,
  to,
  actor_type,
  actor_name: actor_type === "SYSTEM" ? "" : "Asha",
});

describe("describeEvent", () => {
  it("writes each action as a sentence", () => {
    expect(describeEvent(ev("STATUS_CHANGED", "WAITING_FOR_USER", "OPEN"))).toBe(
      "Asha changed the status from Waiting for user to Open",
    );
    expect(describeEvent(ev("FILE_ATTACHED", null, "1"))).toBe("Asha attached a file");
    expect(describeEvent(ev("FILE_ATTACHED", null, "3"))).toBe("Asha attached 3 files");
    expect(describeEvent(ev("ASSIGNED", null, "x"))).toBe("Asha assigned the ticket");
    expect(describeEvent(ev("ASSIGNED", "x", null))).toBe("Asha unassigned the ticket");
    expect(describeEvent(ev("DISPUTE_RESOLVED", "UNDER_REVIEW", "REFUND_PARTIAL"))).toBe(
      "Asha decided the dispute: Partial refund",
    );
    expect(describeEvent(ev("STATUS_CHANGED", "RESOLVED", "CLOSED", "SYSTEM"))).toBe(
      "Legal Advisory changed the status from Resolved to Closed",
    );
    expect(describeEvent(ev("SOMETHING_NEW"))).toBe("Asha: Something new");
  });

  it("names reasons and outcomes", () => {
    expect(disputeReason("LAWYER_NO_SHOW")).toBe("Lawyer did not attend");
    expect(outcomeLabel("NO_REFUND")).toBe("No refund");
    expect(outcomeLabel(null)).toBe("—");
  });
});

describe("rupeesToPaise", () => {
  it("parses rupees with up to two decimals", () => {
    expect(rupeesToPaise("1,500")).toBe(150000);
    expect(rupeesToPaise("₹750.5")).toBe(75050);
    expect(rupeesToPaise("0.01")).toBe(1);
    for (const bad of ["", "0", "-5", "1.234", "abc", "1e5", "10000000000"])
      expect(rupeesToPaise(bad)).toBeNull();
  });
});

describe("attachmentProblem", () => {
  it("accepts PDF, JPEG and PNG under 10 MB", () => {
    expect(attachmentProblem({ name: "a.pdf", size: 100, type: "application/pdf" })).toBeNull();
    expect(attachmentProblem({ name: "a.docx", size: 100, type: "application/msword" })).toMatch(/only PDF/);
    expect(attachmentProblem({ name: "big.png", size: 11 * 1024 * 1024, type: "image/png" })).toMatch(
      /10 MB/,
    );
    expect(attachmentProblem({ name: "empty.pdf", size: 0, type: "application/pdf" })).toMatch(/10 MB/);
  });
});
