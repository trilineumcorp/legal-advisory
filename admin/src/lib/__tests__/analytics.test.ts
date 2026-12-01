import { describe, expect, it } from "vitest";

import {
  addDays,
  bucketLabel,
  formatValue,
  niceTicks,
  presets,
  readFilter,
  todayInIndia,
} from "@/lib/console/analytics";

describe("dates", () => {
  it("uses the India day", () => {
    // 20:00 UTC on 17 Nov is 01:30 on 18 Nov in India.
    expect(todayInIndia(new Date("2026-11-17T20:00:00Z"))).toBe("2026-11-18");
    expect(todayInIndia(new Date("2026-11-17T10:00:00Z"))).toBe("2026-11-17");
  });

  it("moves across months and leap days", () => {
    expect(addDays("2026-03-01", -1)).toBe("2026-02-28");
    expect(addDays("2028-03-01", -1)).toBe("2028-02-29");
    expect(addDays("2026-12-31", 1)).toBe("2027-01-01");
  });

  it("builds presets ending today", () => {
    const p = Object.fromEntries(presets("2026-11-18").map((x) => [x.key, x]));
    expect(p["7d"]).toMatchObject({ from: "2026-11-12", to: "2026-11-18" });
    expect(p["30d"]?.from).toBe("2026-10-20");
    expect(p["12m"]?.from).toBe("2025-11-18");
    expect(p.mtd?.from).toBe("2026-11-01");
  });
});

describe("readFilter", () => {
  it("keeps valid values only", () => {
    expect(readFilter({ from: "2026-11-01", to: "2026-11-18", interval: "week" })).toEqual({
      from: "2026-11-01",
      to: "2026-11-18",
      interval: "week",
      query: "from=2026-11-01&to=2026-11-18&interval=week",
    });
    expect(readFilter({ from: "yesterday", to: ["2026-11-18", "x"], interval: "hour" })).toEqual({
      from: "",
      to: "2026-11-18",
      interval: "",
      query: "to=2026-11-18",
    });
  });
});

describe("niceTicks", () => {
  it("rounds to clean steps covering the maximum", () => {
    expect(niceTicks(0)).toEqual([0, 1]);
    expect(niceTicks(7)).toEqual([0, 2, 4, 6, 8]);
    expect(niceTicks(100)).toEqual([0, 20, 40, 60, 80, 100]);
    expect(niceTicks(1234)).toEqual([0, 250, 500, 750, 1000, 1250]);
    const t = niceTicks(0.37);
    expect(t[0]).toBe(0);
    expect(t[t.length - 1]).toBeGreaterThanOrEqual(0.37);
  });
});

describe("formatValue", () => {
  it("formats counts, money in paise and ratios", () => {
    expect(formatValue(1284, "count")).toBe("1,284");
    expect(formatValue(128400, "count")).toBe("1.3L");
    expect(formatValue(150000, "money")).toBe("₹1,500");
    expect(formatValue(0.125, "percent")).toBe("12.5%");
    expect(formatValue(null, "percent")).toBe("—");
  });

  it("labels buckets", () => {
    expect(bucketLabel("2026-11-18", "day")).toBe("18 Nov");
    expect(bucketLabel("2026-11-01", "month")).toBe("Nov 2026");
  });
});
