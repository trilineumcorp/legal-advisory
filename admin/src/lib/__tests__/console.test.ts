import { describe, expect, it } from "vitest";

import { formatBytes, formatMoney, humanize } from "@/lib/console/format";
import {
  apiQuery,
  ariaSort,
  listHref,
  pageCount,
  readList,
  toggleSort,
  type ListSpec,
} from "@/lib/console/list";

const spec: ListSpec = {
  filters: { status: ["ACTIVE", "SUSPENDED"], from: "date", lawyer_id: "uuid" },
  sorts: ["-created", "created", "name", "-name", "-total"],
  defaultSort: "-created",
  search: true,
};

describe("readList", () => {
  it("keeps allowed values only", () => {
    const s = readList(
      {
        page: "3",
        page_size: "50",
        q: "  asha ",
        sort: "name",
        status: "SUSPENDED",
        from: "2026-11-01",
        lawyer_id: "01890a5d-ac96-774b-bcce-b302099a8057",
      },
      spec,
    );
    expect(s).toEqual({
      page: 3,
      pageSize: 50,
      q: "asha",
      sort: "name",
      filters: { status: "SUSPENDED", from: "2026-11-01", lawyer_id: "01890a5d-ac96-774b-bcce-b302099a8057" },
    });
  });

  it("drops anything else", () => {
    const s = readList(
      {
        page: "-1",
        page_size: "7",
        sort: "password_hash",
        status: "' OR 1=1",
        from: "yesterday",
        lawyer_id: "../me",
        extra: "x",
      },
      spec,
    );
    expect(s).toEqual({ page: 1, pageSize: 25, q: "", sort: "-created", filters: {} });
    expect(readList({ q: "x".repeat(500) }, spec).q).toHaveLength(100);
    expect(readList({ q: "anything" }, { ...spec, search: false }).q).toBe("");
    expect(readList({ status: ["ACTIVE", "SUSPENDED"] }, spec).filters).toEqual({ status: "ACTIVE" });
  });

  it("accepts short codes for code filters", () => {
    const codes: ListSpec = { filters: { action: "code" }, sorts: ["-occurred"], defaultSort: "-occurred" };
    expect(readList({ action: "payout." }, codes).filters).toEqual({ action: "payout." });
    expect(readList({ action: "auth.login_failed" }, codes).filters).toEqual({ action: "auth.login_failed" });
    for (const bad of ["payout%", "Payout", "a b", "x".repeat(101), "_x"]) {
      expect(readList({ action: bad }, codes).filters).toEqual({});
    }
  });
});

describe("links", () => {
  const state = readList({ page: "4", q: "asha", status: "ACTIVE", sort: "name" }, spec);

  it("builds the API query", () => {
    expect(apiQuery(state)).toBe("page=4&page_size=25&sort=name&q=asha&status=ACTIVE");
  });

  it("returns to page 1 when anything but the page changes", () => {
    expect(listHref("/users", state, { sort: "-name" })).toBe("/users?q=asha&sort=-name&status=ACTIVE");
    expect(listHref("/users", state, { page: 5 })).toBe("/users?page=5&q=asha&sort=name&status=ACTIVE");
    expect(listHref("/users", state, { filters: { status: "" } })).toBe("/users?q=asha&sort=name");
  });

  it("toggles sorts", () => {
    expect(toggleSort("-created", "name", spec.sorts)).toBe("name");
    expect(toggleSort("name", "name", spec.sorts)).toBe("-name");
    expect(toggleSort("-name", "name", spec.sorts)).toBe("name");
    expect(toggleSort("name", "total", spec.sorts)).toBe("-total");
    expect(toggleSort("-total", "total", spec.sorts)).toBe("-total");
    expect(ariaSort("-name", "name")).toBe("descending");
    expect(ariaSort("name", "name")).toBe("ascending");
    expect(ariaSort("name", "created")).toBe("none");
  });

  it("counts pages", () => {
    expect(pageCount(0, 25)).toBe(1);
    expect(pageCount(51, 25)).toBe(3);
  });
});

describe("format", () => {
  it("formats paise and codes", () => {
    expect(formatMoney(150000)).toBe("₹1,500.00");
    expect(formatMoney(null)).toBe("—");
    expect(formatBytes(2048)).toBe("2.0 KB");
    expect(humanize("PENDING_CUSTOMER")).toBe("Pending customer");
  });
});
