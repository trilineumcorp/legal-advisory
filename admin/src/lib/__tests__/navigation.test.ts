import { describe, expect, it } from "vitest";

import { hasPermission, isPermission, PERMISSIONS, type Permission } from "@/lib/auth/permissions";
import { NAV_ITEMS, visibleNav } from "@/lib/navigation";

const holder = (...permissions: Permission[]) => ({ permissions });

describe("permissions", () => {
  it("rejects unknown permission codes", () => {
    expect(isPermission("refund.create")).toBe(true);
    expect(isPermission("refund.create.everything")).toBe(false);
  });

  it("treats a missing session as having no permissions", () => {
    expect(hasPermission(null, "dashboard.read")).toBe(false);
  });
});

describe("navigation", () => {
  it("uses unique keys and hrefs that all map to known permissions", () => {
    expect(new Set(NAV_ITEMS.map((i) => i.key)).size).toBe(NAV_ITEMS.length);
    expect(new Set(NAV_ITEMS.map((i) => i.href)).size).toBe(NAV_ITEMS.length);
    for (const item of NAV_ITEMS) expect(PERMISSIONS).toContain(item.permission);
  });

  it("shows nothing without a session", () => {
    expect(visibleNav(null)).toEqual([]);
  });

  it("shows only permitted items, grouped", () => {
    const groups = visibleNav(holder("dashboard.read", "support.read", "review.moderate"));
    const keys = groups.flatMap((g) => g.items.map((i) => i.key));
    expect(keys).toEqual(["dashboard", "reviews", "support", "disputes"]);
    expect(groups.map((g) => g.group)).toEqual(["Overview", "Trust & safety", "Operations"]);
  });

  it("hides administration from support staff", () => {
    const keys = visibleNav(holder("dashboard.read", "support.read", "support.manage")).flatMap((g) =>
      g.items.map((i) => i.key),
    );
    expect(keys).not.toContain("admin-users");
    expect(keys).not.toContain("roles");
  });
});
