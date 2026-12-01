import { createElement } from "react";
import { renderToStaticMarkup } from "react-dom/server";
import { describe, expect, it } from "vitest";

import { SegmentedBar } from "@/components/charts/bar-list";
import { LineChart, type ChartPoint } from "@/components/charts/line-chart";

const series = [
  { key: "a", label: "Paid bookings", slot: 1 as const },
  { key: "b", label: "Completed", slot: 2 as const },
];

function render(points: ChartPoint[], format: "count" | "money" | "percent" = "count") {
  return renderToStaticMarkup(
    createElement(LineChart, { title: "Test", series, points, interval: "day", format }),
  );
}

function days(n: number, value: (i: number) => number | null): ChartPoint[] {
  return Array.from({ length: n }, (_, i) => ({
    bucket: `2026-11-${String(i + 1).padStart(2, "0")}`,
    values: { a: value(i), b: value(i) === null ? null : (value(i) ?? 0) / 2 },
  }));
}

describe("LineChart", () => {
  it("draws valid geometry for empty, single and gappy series", () => {
    for (const points of [
      days(0, () => 0),
      days(1, () => 5),
      days(30, () => 0),
      days(30, (i) => (i % 7 === 3 ? null : i)),
    ]) {
      const html = render(points);
      expect(html).not.toMatch(/NaN|Infinity|undefined/);
    }
  });

  it("thins the x labels and keeps every value in the table", () => {
    const html = render(days(30, (i) => i * 3));
    const axisLabels = html.match(/text-anchor="middle"/g) ?? [];
    expect(axisLabels.length).toBeLessThan(30);
    // Header row plus one row per day.
    expect((html.match(/<tr/g) ?? []).length).toBe(31);
  });

  it("formats money and percent axes", () => {
    expect(
      render(
        days(5, (i) => i * 150000),
        "money",
      ),
    ).toContain("₹");
    expect(
      render(
        days(5, (i) => (i === 0 ? null : i / 10)),
        "percent",
      ),
    ).toContain("%");
  });

  it("does not stack end labels that would collide", () => {
    // Both series end at the same value: one end label only.
    const points = days(3, () => 10).map((p) => ({ ...p, values: { a: 10, b: 10 } }));
    const html = render(points);
    expect((html.match(/font-size="12"/g) ?? []).length).toBe(1);
  });
});

describe("SegmentedBar", () => {
  it("prints shares only where they fit and lists every part", () => {
    const html = renderToStaticMarkup(
      createElement(SegmentedBar, {
        caption: "Who cancelled",
        parts: [
          { key: "c", label: "Client", value: 9, slot: 1 },
          { key: "l", label: "Lawyer", value: 1, slot: 2 },
          { key: "s", label: "System", value: 0, slot: 4 },
        ],
      }),
    );
    expect(html).toContain(">90%<");
    expect(html).not.toContain(">10%<"); // 10% is too narrow for its label
    expect(html).toContain("System");
    expect(html).toContain("Lawyer 1");
  });

  it("says so when there is nothing", () => {
    const html = renderToStaticMarkup(
      createElement(SegmentedBar, {
        caption: "x",
        parts: [{ key: "c", label: "Client", value: 0, slot: 1 }],
      }),
    );
    expect(html).toContain("None in this period");
  });
});
