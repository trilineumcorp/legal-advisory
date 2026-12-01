import { describe, expect, it } from "vitest";

import { csvCell, reportCsv, reportQuery } from "@/lib/console/report";

describe("reportQuery", () => {
  it("keeps valid dates only", () => {
    expect(reportQuery({ from: "2026-10-01", to: "2026-10-31" })).toEqual({
      from: "2026-10-01",
      to: "2026-10-31",
      qs: "from=2026-10-01&to=2026-10-31",
    });
    expect(reportQuery({ from: "yesterday", to: ["2026-10-31", "x"] }).qs).toBe("to=2026-10-31");
    expect(reportQuery({}).qs).toBe("");
  });
});

describe("csv", () => {
  it("quotes and defuses formulas", () => {
    expect(csvCell("plain")).toBe("plain");
    expect(csvCell('a,"b"')).toBe('"a,""b"""');
    expect(csvCell("=HYPERLINK(1)")).toBe("'=HYPERLINK(1)");
    expect(csvCell("@SUM")).toBe("'@SUM");
    expect(csvCell(-5)).toBe("-5");
  });

  it("writes one metric per row, money in rupees", () => {
    const csv = reportCsv({
      from: "2026-10-01",
      to: "2026-10-31",
      new_users: 12,
      bookings_by_status: { REFUNDED: 1, COMPLETED: 4 },
      gmv: 1250050,
      revenue: 125005,
      refunds: 99,
      refund_count: 1,
      paid_out: 0,
    });
    expect(csv.split("\r\n")).toEqual([
      "metric,value",
      "period_from,2026-10-01",
      "period_to,2026-10-31",
      "new_accounts,12",
      "gross_booking_value_inr,12500.50",
      "platform_revenue_inr,1250.05",
      "refunds_inr,0.99",
      "refund_count,1",
      "paid_out_to_lawyers_inr,0.00",
      "bookings_completed,4",
      "bookings_refunded,1",
      "",
    ]);
  });
});
