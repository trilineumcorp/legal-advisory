// @vitest-environment jsdom
import { render, screen, within } from "@testing-library/react";
import { describe, expect, it } from "vitest";

import { DataTable } from "@/components/console/data-table";
import { ListToolbar } from "@/components/console/list-toolbar";
import { Pagination } from "@/components/console/pagination";
import type { ListState } from "@/lib/console/list";

const state = (over: Partial<ListState> = {}): ListState => ({
  page: 1,
  pageSize: 25,
  q: "",
  sort: "-created_at",
  filters: {},
  ...over,
});

describe("DataTable", () => {
  const columns = [
    { label: "Name", sort: "name" },
    { label: "Status" },
    { label: "Created", sort: "created_at" },
  ];
  const sorts = ["name", "-name", "created_at", "-created_at"];
  const rows = [
    { key: "a", cells: ["Asha Rao", "ACTIVE", "1 Oct"] },
    { key: "b", cells: ["Ravi Menon", "SUSPENDED", "2 Oct"] },
  ];

  it("renders rows under an accessible caption", () => {
    render(
      <DataTable
        base="/users"
        state={state()}
        sorts={sorts}
        columns={columns}
        rows={rows}
        empty={{ title: "No users", message: "" }}
        caption="Users"
      />,
    );
    const table = screen.getByRole("table", { name: "Users" });
    const bodyRows = within(table).getAllByRole("row").slice(1);
    expect(bodyRows.map((r) => within(r).getAllByRole("cell")[0]!.textContent)).toEqual([
      "Asha Rao",
      "Ravi Menon",
    ]);
  });

  it("sortable headers link to the next sort and report the current one", () => {
    render(
      <DataTable
        base="/users"
        state={state({ sort: "-created_at", q: "asha", filters: { status: "ACTIVE" } })}
        sorts={sorts}
        columns={columns}
        rows={rows}
        empty={{ title: "No users", message: "" }}
        caption="Users"
      />,
    );
    const created = screen.getByRole("columnheader", { name: /Created/ });
    expect(created).toHaveAttribute("aria-sort", "descending");
    // Descending → ascending; the search and filters are kept; back to page 1.
    expect(within(created).getByRole("link")).toHaveAttribute(
      "href",
      "/users?q=asha&sort=created_at&status=ACTIVE",
    );
    const name = screen.getByRole("columnheader", { name: /Name/ });
    expect(name).toHaveAttribute("aria-sort", "none");
    expect(within(name).getByRole("link")).toHaveAttribute("href", "/users?q=asha&sort=name&status=ACTIVE");
    // A column without a sort is plain text.
    expect(within(screen.getByRole("columnheader", { name: "Status" })).queryByRole("link")).toBeNull();
  });

  it("explains an empty list instead of drawing an empty table", () => {
    render(
      <DataTable
        base="/users"
        state={state()}
        sorts={sorts}
        columns={columns}
        rows={[]}
        empty={{ title: "No users match", message: "Try another search." }}
        caption="Users"
      />,
    );
    expect(screen.queryByRole("table")).toBeNull();
    expect(screen.getByText("No users match")).toBeInTheDocument();
    expect(screen.getByText("Try another search.")).toBeInTheDocument();
  });
});

describe("Pagination", () => {
  it("first page: no previous link, a next link that keeps the view", () => {
    render(<Pagination base="/bookings" state={state({ q: "LA-BK" })} total={60} />);
    const nav = screen.getByRole("navigation", { name: "Pagination" });
    expect(nav).toHaveTextContent("1–25 of 60");
    expect(nav).toHaveTextContent("Page 1 of 3");
    expect(within(nav).queryByRole("link", { name: "Previous" })).toBeNull();
    expect(within(nav).getByRole("link", { name: "Next" })).toHaveAttribute(
      "href",
      "/bookings?page=2&q=LA-BK&sort=-created_at",
    );
  });

  it("last page: no next link", () => {
    render(<Pagination base="/bookings" state={state({ page: 3 })} total={60} />);
    const nav = screen.getByRole("navigation", { name: "Pagination" });
    expect(nav).toHaveTextContent("51–60 of 60");
    expect(within(nav).getByRole("link", { name: "Previous" })).toHaveAttribute(
      "href",
      "/bookings?page=2&sort=-created_at",
    );
    expect(within(nav).queryByRole("link", { name: "Next" })).toBeNull();
  });

  it("an empty list is one empty page", () => {
    render(<Pagination base="/bookings" state={state()} total={0} />);
    expect(screen.getByRole("navigation", { name: "Pagination" })).toHaveTextContent("0–0 of 0");
    expect(screen.queryAllByRole("link")).toHaveLength(0);
  });
});

describe("ListToolbar", () => {
  const filters = [
    {
      name: "status",
      label: "Status",
      options: [
        { value: "ACTIVE", label: "Active" },
        { value: "SUSPENDED", label: "Suspended" },
      ],
    },
  ];

  it("is a GET search form that keeps the sort and shows the current filters", () => {
    render(
      <ListToolbar
        base="/users"
        state={state({ q: "asha", filters: { status: "SUSPENDED", from: "2026-10-01" } })}
        search="Name, phone or email"
        filters={filters}
        dates={[{ name: "from", label: "From" }]}
      />,
    );
    const form = screen.getByRole("search");
    expect(form).toHaveAttribute("method", "get");
    expect(form).toHaveAttribute("action", "/users");
    expect(screen.getByRole("searchbox", { name: "Search" })).toHaveValue("asha");
    expect(screen.getByRole("combobox", { name: "Status" })).toHaveValue("SUSPENDED");
    expect(screen.getByLabelText("From")).toHaveValue("2026-10-01");
    expect(form.querySelector('input[type="hidden"][name="sort"]')).toHaveValue("-created_at");
    expect(screen.getByRole("link", { name: "Clear" })).toHaveAttribute("href", "/users?sort=-created_at");
  });

  it("offers no Clear link when nothing is filtered", () => {
    render(<ListToolbar base="/users" state={state()} search="Search" filters={filters} />);
    expect(screen.queryByRole("link", { name: "Clear" })).toBeNull();
    expect(screen.getByRole("combobox", { name: "Status" })).toHaveValue("");
  });
});
