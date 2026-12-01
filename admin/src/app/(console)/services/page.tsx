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
import { formatCount, formatMoney, humanize } from "@/lib/console/format";
import { listHref, readList, type ListSpec, type SearchParams } from "@/lib/console/list";
import { categorySchema } from "@/lib/console/schemas";
import { navItem } from "@/lib/navigation";

import { activateService, createService, deactivateService } from "./actions";

export const metadata: Metadata = { title: navItem("services").label };

const BASE = "/services";
const SPEC: ListSpec = {
  filters: { status: ["active", "inactive"] },
  sorts: ["name", "-name", "-lawyers"],
  defaultSort: "name",
  search: true,
};

const templateSchema = z.object({
  id: z.string(),
  category_id: z.string(),
  slug: z.string(),
  name: z.string(),
  allowed_modes: z.array(z.string()),
  allowed_durations: z.array(z.number()),
  min_price: z.object({ amount: z.number() }),
  max_price: z.object({ amount: z.number() }),
  is_active: z.boolean(),
  active_lawyer_services: z.number(),
});

const input = "mt-1 block w-full rounded-md border border-slate-300 px-3 py-2 text-sm";

/** Service templates lawyers build their services on, with price bounds. */
export default async function ServicesPage({ searchParams }: { searchParams: Promise<SearchParams> }) {
  const item = navItem("services");
  await requirePermission(item.permission);
  const state = readList(await searchParams, SPEC);
  const [res, cats] = await Promise.all([
    adminGet(
      `/api/v1/admin/services?status=${state.filters.status ?? "all"}`,
      z.object({ items: z.array(templateSchema) }),
    ),
    adminGet("/api/v1/admin/categories?status=active", z.object({ items: z.array(categorySchema) })),
  ]);
  const categories = cats.ok ? cats.data.items : [];
  const names = new Map(categories.map((c) => [c.id, c.name]));

  let rows = res.ok ? res.data.items : [];
  const q = state.q.toLowerCase();
  if (q) rows = rows.filter((s) => s.name.toLowerCase().includes(q) || s.slug.includes(q));
  rows = [...rows].sort((a, b) =>
    state.sort === "-name"
      ? b.name.localeCompare(a.name)
      : state.sort === "-lawyers"
        ? b.active_lawyer_services - a.active_lawyer_services
        : a.name.localeCompare(b.name),
  );
  const pageRows = rows.slice((state.page - 1) * state.pageSize, state.page * state.pageSize);

  return (
    <>
      <PageHeader
        title={item.label}
        description="Service templates lawyers offer, with the modes, durations and price range allowed."
        actions={
          <ConfirmAction
            label="New service"
            title="New service template"
            description="Lawyers can offer it once it is active."
            confirmLabel="Create"
            action={createService}
          >
            <div className="space-y-3 text-sm">
              <label className="block">
                <span className="font-medium">Category</span>
                <select name="category_id" required className={input}>
                  {categories.map((c) => (
                    <option key={c.id} value={c.id}>
                      {c.name}
                    </option>
                  ))}
                </select>
              </label>
              <label className="block">
                <span className="font-medium">Name</span>
                <input name="name" required maxLength={120} className={input} />
              </label>
              <label className="block">
                <span className="font-medium">Description</span>
                <textarea name="description" maxLength={2000} rows={2} className={input} />
              </label>
              <fieldset>
                <legend className="font-medium">Modes</legend>
                <div className="mt-1 flex flex-wrap gap-3">
                  {["VIDEO", "AUDIO", "CHAT", "IN_PERSON"].map((m) => (
                    <label key={m} className="flex items-center gap-1">
                      <input type="checkbox" name={`mode_${m}`} /> {humanize(m)}
                    </label>
                  ))}
                </div>
              </fieldset>
              <fieldset>
                <legend className="font-medium">Durations (minutes)</legend>
                <div className="mt-1 flex flex-wrap gap-3">
                  {[15, 30, 45, 60, 90, 120].map((d) => (
                    <label key={d} className="flex items-center gap-1">
                      <input type="checkbox" name={`duration_${d}`} /> {d}
                    </label>
                  ))}
                </div>
              </fieldset>
              <div className="grid grid-cols-2 gap-3">
                <label className="block">
                  <span className="font-medium">Minimum price (₹)</span>
                  <input name="min_price" type="number" min={1} step="0.01" required className={input} />
                </label>
                <label className="block">
                  <span className="font-medium">Maximum price (₹)</span>
                  <input name="max_price" type="number" min={1} step="0.01" required className={input} />
                </label>
              </div>
            </div>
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
            caption="Services"
            columns={[
              { label: "Name", sort: "name" },
              { label: "Category" },
              { label: "Modes" },
              { label: "Price range" },
              { label: "Lawyers offering", sort: "lawyers" },
              { label: "Status" },
              { label: "" },
            ]}
            rows={pageRows.map((s) => ({
              key: s.id,
              cells: [
                <span key="n" className="font-medium">
                  {s.name}
                </span>,
                names.get(s.category_id) ?? "—",
                s.allowed_modes.map(humanize).join(", "),
                `${formatMoney(s.min_price.amount)} – ${formatMoney(s.max_price.amount)}`,
                formatCount(s.active_lawyer_services),
                <Badge key="s" value={s.is_active ? "ACTIVE" : "INACTIVE"} />,
                s.is_active ? (
                  <ConfirmAction
                    key="a"
                    small
                    label="Deactivate"
                    title={`Deactivate ${s.name}?`}
                    description="No new lawyer services can use it. Choose whether existing ones stop too."
                    confirmLabel="Deactivate"
                    tone="danger"
                    reason={{ label: "Reason", minLength: 5 }}
                    action={deactivateService.bind(null, s.id)}
                  >
                    <label className="flex items-start gap-2 text-sm">
                      <input type="checkbox" name="retire_lawyer_services" className="mt-0.5" />
                      Also stop the {formatCount(s.active_lawyer_services)} lawyer services built on it
                    </label>
                  </ConfirmAction>
                ) : (
                  <ConfirmAction
                    key="a"
                    small
                    label="Activate"
                    title={`Activate ${s.name}?`}
                    description="Lawyers can offer it again."
                    confirmLabel="Activate"
                    reason={{ label: "Reason", minLength: 5 }}
                    action={activateService.bind(null, s.id)}
                  />
                ),
              ],
            }))}
            empty={{ title: "No services found", message: "Try another search or clear the filters." }}
          />
          <Pagination base={BASE} state={state} total={rows.length} />
        </>
      ) : (
        <ErrorState failure={res} retryHref={listHref(BASE, state, { page: state.page })} />
      )}
    </>
  );
}
