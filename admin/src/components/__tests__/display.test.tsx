// @vitest-environment jsdom
import { render, screen, within } from "@testing-library/react";
import { describe, expect, it } from "vitest";

import { Badge } from "@/components/console/badge";
import { ErrorState } from "@/components/console/error-state";
import { StatusTimeline } from "@/components/console/status-timeline";
import type { StatusEvent } from "@/lib/console/schemas";

describe("Badge", () => {
  it("shows a status in words, coloured by meaning", () => {
    const { rerender } = render(<Badge value="REFUND_PENDING" />);
    expect(screen.getByText("Refund pending")).toHaveClass("bg-amber-50");
    rerender(<Badge value="SUSPENDED" />);
    expect(screen.getByText("Suspended")).toHaveClass("bg-red-50");
    rerender(<Badge value="SOMETHING_NEW" />);
    expect(screen.getByText("Something new")).toHaveClass("bg-slate-100");
    rerender(<Badge value={null} />);
    expect(screen.getByText("—")).toBeInTheDocument();
  });
});

describe("ErrorState", () => {
  it("shows the API's message and a retry link", () => {
    render(
      <ErrorState
        failure={{
          ok: false,
          status: 502,
          code: "UPSTREAM_UNAVAILABLE",
          message: "The API is unavailable.",
          fields: {},
        }}
        retryHref="/users?page=2"
      />,
    );
    const alert = screen.getByRole("alert");
    expect(alert).toHaveTextContent("This could not be loaded.");
    expect(alert).toHaveTextContent("The API is unavailable.");
    expect(within(alert).getByRole("link", { name: "Try again" })).toHaveAttribute("href", "/users?page=2");
    expect(alert).not.toHaveTextContent("UPSTREAM_UNAVAILABLE");
  });
});

describe("StatusTimeline", () => {
  const event = (over: Partial<StatusEvent>): StatusEvent => ({
    id: "0192f5a6-0000-7000-8000-000000000001",
    verification_id: null,
    action: "APPROVED",
    from_status: "UNDER_REVIEW",
    to_status: "APPROVED",
    actor_type: "ADMIN",
    actor_id: "0192f5a6-0000-7000-8000-0000000000aa",
    actor_name: "Priya Nair",
    reason: null,
    occurred_at: "2026-10-05T09:30:00Z",
    backfilled: false,
    ...over,
  });

  it("lists who changed what, from and to, when and why", () => {
    render(
      <StatusTimeline
        events={[
          event({
            id: "0192f5a6-0000-7000-8000-000000000002",
            action: "SUSPENDED",
            from_status: "APPROVED",
            to_status: "SUSPENDED",
            reason: "Complaint under investigation.",
          }),
          event({}),
          event({
            id: "0192f5a6-0000-7000-8000-000000000003",
            action: "SUBMITTED",
            from_status: null,
            to_status: "SUBMITTED",
            actor_type: "LAWYER",
            actor_name: null,
            backfilled: true,
          }),
        ]}
      />,
    );
    const items = screen.getAllByRole("listitem");
    expect(items).toHaveLength(3);
    const [suspended, approved, submitted] = items as [HTMLElement, HTMLElement, HTMLElement];
    expect(suspended).toHaveTextContent("Approved");
    expect(suspended).toHaveTextContent("Suspended");
    expect(within(suspended).getByLabelText("changed to")).toBeInTheDocument();
    expect(suspended).toHaveTextContent("Priya Nair (staff)");
    expect(within(suspended).getByText("Complaint under investigation.")).toBeInTheDocument();
    expect(approved.querySelector("time")).toHaveAttribute("dateTime", "2026-10-05T09:30:00Z");
    expect(submitted).toHaveTextContent("The lawyer (lawyer)");
    expect(within(submitted).queryByLabelText("changed to")).toBeNull();
    expect(submitted).toHaveTextContent("Reconstructed from records");
  });

  it("says when there is no history", () => {
    render(<StatusTimeline events={[]} />);
    expect(screen.getByText("No status changes yet.")).toBeInTheDocument();
  });
});
