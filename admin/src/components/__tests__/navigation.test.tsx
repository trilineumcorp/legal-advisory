// @vitest-environment jsdom
import { render, screen, within } from "@testing-library/react";
import { beforeEach, describe, expect, it, vi } from "vitest";

import { Sidebar } from "@/components/layout/sidebar";
import { Topbar } from "@/components/layout/topbar";
import { PERMISSIONS, type Permission } from "@/lib/auth/permissions";
import { NAV_ITEMS, visibleNav } from "@/lib/navigation";

const pathname = vi.hoisted(() => ({ current: "/dashboard" }));
vi.mock("next/navigation", () => ({ usePathname: () => pathname.current }));

function links(nav: HTMLElement) {
  return within(nav)
    .getAllByRole("link")
    .map((a) => ({ label: a.textContent, href: a.getAttribute("href") }));
}

describe("Sidebar", () => {
  beforeEach(() => {
    pathname.current = "/dashboard";
  });

  it("shows exactly the pages the staff member's permissions allow", () => {
    const support: Permission[] = ["dashboard.read", "support.read", "booking.read", "user.read"];
    render(<Sidebar groups={visibleNav({ permissions: support })} />);
    const shown = links(screen.getByRole("navigation", { name: "Main" }));
    const expected = NAV_ITEMS.filter((i) => support.includes(i.permission)).map((i) => ({
      label: i.label,
      href: i.href,
    }));
    expect(shown).toEqual(expected);
    // Nothing that needs another permission is even rendered.
    for (const item of NAV_ITEMS.filter((i) => !support.includes(i.permission))) {
      expect(screen.queryByRole("link", { name: item.label })).not.toBeInTheDocument();
    }
  });

  it("shows every page to a holder of every permission, grouped", () => {
    render(<Sidebar groups={visibleNav({ permissions: [...PERMISSIONS] })} />);
    const nav = screen.getByRole("navigation", { name: "Main" });
    expect(links(nav)).toHaveLength(NAV_ITEMS.length);
    for (const group of new Set(NAV_ITEMS.map((i) => i.group))) {
      expect(within(nav).getByText(group)).toBeInTheDocument();
    }
  });

  it("shows nothing without a session", () => {
    render(<Sidebar groups={visibleNav(null)} />);
    expect(screen.queryAllByRole("link")).toHaveLength(0);
  });

  it("marks the current page, including its sub-pages", () => {
    pathname.current = "/support/0192f5a6-0000-7000-8000-000000000001";
    render(<Sidebar groups={visibleNav({ permissions: ["support.read", "dashboard.read"] })} />);
    const support = NAV_ITEMS.find((i) => i.permission === "support.read")!;
    expect(screen.getByRole("link", { name: support.label })).toHaveAttribute("aria-current", "page");
    expect(screen.getByRole("link", { name: "Dashboard" })).not.toHaveAttribute("aria-current");
  });
});

describe("Topbar", () => {
  it("shows who is signed in and signs out with a POST form", () => {
    render(
      <Topbar
        fullName="Priya Nair"
        roles={["ADMIN", "SUPPORT"]}
        groups={visibleNav({ permissions: ["dashboard.read"] })}
      />,
    );
    expect(screen.getByText("Priya Nair")).toBeInTheDocument();
    expect(screen.getByText("Admin, Support")).toBeInTheDocument();
    const signOut = screen.getByRole("button", { name: "Sign out" });
    const form = signOut.closest("form")!;
    // Never a link: a GET could be triggered by another site.
    expect(form).toHaveAttribute("method", "post");
    expect(form).toHaveAttribute("action", "/api/auth/logout");
  });
});
