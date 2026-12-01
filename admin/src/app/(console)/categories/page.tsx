import type { Metadata } from "next";
import { z } from "zod";

import { Badge } from "@/components/console/badge";
import { ConfirmAction } from "@/components/console/confirm-action";
import { DataTable } from "@/components/console/data-table";
import { ErrorState } from "@/components/console/error-state";
import { ListToolbar } from "@/components/console/list-toolbar";
import { Pagination } from "@/components/console/pagination";
import { PageHeader } from "@/components/layout/page-header";
import { adminGet } from "@/lib/api/admin";
import { requirePermission } from "@/lib/auth/dal";
import { formatDate } from "@/lib/console/format";
import { listHref, readList, type ListSpec, type SearchParams } from "@/lib/console/list";
import { categorySchema } from "@/lib/console/schemas";
import { navItem } from "@/lib/navigation";

import { createCategory, setCategoryActive, updateCategory } from "./actions";

export const metadata: Metadata = { title: navItem("categories").label };

const BASE = "/categories";
const SPEC: ListSpec = {
  filters: { status: ["active", "inactive"] },
  sorts: ["order", "name", "-name", "-updated"],
  defaultSort: "order",
  search: true,
};

const input = "mt-1 block w-full rounded-md border border-slate-300 px-3 py-2 text-sm";

function Fields({ c }: { c?: z.output<typeof categorySchema> }) {
  return (
    <div className="space-y-3 text-sm">
      <label className="block">
        <span className="font-medium">Name</span>
        <input name="name" required maxLength={100} defaultValue={c?.name} className={input} />
      </label>
      <label className="block">
        <span className="font-medium">Description</span>
        <textarea
          name="description"
          maxLength={1000}
          rows={2}
          defaultValue={c?.description ?? ""}
          className={input}
        />
      </label>
      <label className="block">
        <span className="font-medium">Order</span>
        <input
          name="sort_order"
          type="number"
          min={0}
          max={100000}
          defaultValue={c?.sort_order ?? 0}
          className={input}
        />
      </label>
    </div>
  );
}

/**
 * The catalogue is small, so the API returns it whole; this page searches,
 * sorts and pages it on the server.
 */
export default async function CategoriesPage({ searchParams }: { searchParams: Promise<SearchParams> }) {
  const item = navItem("categories");
  await requirePermission(item.permission);
  const state = readList(await searchParams, SPEC);
  const res = await adminGet(
    `/api/v1/admin/categories?status=${state.filters.status ?? "all"}`,
    z.object({ items: z.array(categorySchema) }),
  );

  let rows = res.ok ? res.data.items : [];
  const q = state.q.toLowerCase();
  if (q) rows = rows.filter((c) => c.name.toLowerCase().includes(q) || c.slug.includes(q));
  rows = [...rows].sort((a, b) => {
    switch (state.sort) {
      case "name":
        return a.name.localeCompare(b.name);
      case "-name":
        return b.name.localeCompare(a.name);
      case "-updated":
        return b.updated_at.localeCompare(a.updated_at);
      default:
        return a.sort_order - b.sort_order || a.name.localeCompare(b.name);
    }
  });
  const pageRows = rows.slice((state.page - 1) * state.pageSize, state.page * state.pageSize);
  const names = new Map((res.ok ? res.data.items : []).map((c) => [c.id, c.name]));

  return (
    <>
      <PageHeader
        title={item.label}
        description="Legal categories clients browse. Deactivating hides a category from clients and new services."
        actions={
          <ConfirmAction
            label="New category"
            title="New category"
            description="Clients see it once it is active."
            confirmLabel="Create"
            action={createCategory}
          >
            <Fields />
          </ConfirmAction>
        }
      />
      <ListToolbar
        base={BASE}
        state={state}
        search="Name or slug"
        filters={[
          {
            name: "status",
            label: "Status",
            options: [
              { value: "active", label: "Active" },
              { value: "inactive", label: "Inactive" },
            ],
          },
        ]}
      />
      {res.ok ? (
        <>
          <DataTable
            base={BASE}
            state={state}
            sorts={SPEC.sorts}
            caption="Categories"
            columns={[
              { label: "Name", sort: "name" },
              { label: "Parent" },
              { label: "Order", sort: "order" },
              { label: "Status" },
              { label: "Updated", sort: "updated" },
              { label: "" },
            ]}
            rows={pageRows.map((c) => ({
              key: c.id,
              cells: [
                <span key="n">
                  <span className="font-medium">{c.name}</span>
                  <span className="block text-xs text-slate-500">{c.slug}</span>
                </span>,
                c.parent_id ? (names.get(c.parent_id) ?? "—") : "—",
                c.sort_order,
                <Badge key="s" value={c.is_active ? "ACTIVE" : "INACTIVE"} />,
                formatDate(c.updated_at),
                <span key="a" className="flex flex-wrap gap-2">
                  <ConfirmAction
                    small
                    label="Edit"
                    title={`Edit ${c.name}`}
                    description="Changes show to clients at once."
                    confirmLabel="Save"
                    action={updateCategory.bind(null, c.id)}
                  >
                    <Fields c={c} />
                  </ConfirmAction>
                  <ConfirmAction
                    small
                    label={c.is_active ? "Deactivate" : "Activate"}
                    title={c.is_active ? `Deactivate ${c.name}?` : `Activate ${c.name}?`}
                    description={
                      c.is_active
                        ? "Clients will no longer see it, and no new services can use it. Existing bookings are not affected."
                        : "Clients will see it again."
                    }
                    confirmLabel={c.is_active ? "Deactivate" : "Activate"}
                    tone={c.is_active ? "danger" : "primary"}
                    action={setCategoryActive.bind(null, c.id, !c.is_active)}
                  />
                </span>,
              ],
            }))}
            empty={{ title: "No categories found", message: "Try another search or clear the filters." }}
          />
          <Pagination base={BASE} state={state} total={rows.length} />
        </>
      ) : (
        <ErrorState failure={res} retryHref={listHref(BASE, state, { page: state.page })} />
      )}
    </>
  );
}
