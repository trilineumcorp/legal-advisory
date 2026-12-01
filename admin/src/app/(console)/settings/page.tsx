import type { Metadata } from "next";
import { z } from "zod";

import { Badge } from "@/components/console/badge";
import { ConfirmAction } from "@/components/console/confirm-action";
import { DataTable } from "@/components/console/data-table";
import { ErrorState } from "@/components/console/error-state";
import { ListToolbar, options } from "@/components/console/list-toolbar";
import { Pagination } from "@/components/console/pagination";
import { PageHeader } from "@/components/layout/page-header";
import { adminGet } from "@/lib/api/admin";
import { requirePermission } from "@/lib/auth/dal";
import { hasPermission } from "@/lib/auth/permissions";
import { formatDateTime } from "@/lib/console/format";
import { listHref, readList, type ListSpec, type SearchParams } from "@/lib/console/list";
import { settingSchema } from "@/lib/console/schemas";
import { navItem } from "@/lib/navigation";

import { updateSetting } from "./actions";

export const metadata: Metadata = { title: navItem("settings").label };

const BASE = "/settings";
const KINDS = ["financial", "general"] as const;
const SPEC: ListSpec = {
  filters: { kind: KINDS },
  sorts: ["key", "-key", "-updated"],
  defaultSort: "key",
  search: true,
};

/** Settings in basis points (1/100 of a percent), shown with their percentage. */
function display(key: string, value: unknown): string {
  const text = JSON.stringify(value) ?? "null";
  if (key.endsWith("_bps") && typeof value === "number") return `${value} bps (${(value / 100).toFixed(2)}%)`;
  return text.length > 120 ? `${text.slice(0, 117)}…` : text;
}

/**
 * Platform settings. Only settings the API knows how to check can be edited
 * (the fee and tax rates); the API also decides who may change which.
 */
export default async function SettingsPage({ searchParams }: { searchParams: Promise<SearchParams> }) {
  const item = navItem("settings");
  const session = await requirePermission(item.permission);
  const state = readList(await searchParams, SPEC);
  const res = await adminGet("/api/v1/admin/settings", z.object({ items: z.array(settingSchema) }));

  let rows = res.ok ? res.data.items : [];
  const q = state.q.toLowerCase();
  if (q) rows = rows.filter((s) => s.key.includes(q) || (s.description ?? "").toLowerCase().includes(q));
  if (state.filters.kind) rows = rows.filter((s) => s.financial === (state.filters.kind === "financial"));
  rows = [...rows].sort((a, b) => {
    if (state.sort === "-updated") return b.updated_at.localeCompare(a.updated_at);
    return state.sort === "-key" ? b.key.localeCompare(a.key) : a.key.localeCompare(b.key);
  });
  const pageRows = rows.slice((state.page - 1) * state.pageSize, state.page * state.pageSize);

  return (
    <>
      <PageHeader
        title={item.label}
        description="Platform settings. Fee and tax changes apply to new bookings only; existing bookings keep their prices."
      />
      <ListToolbar
        base={BASE}
        state={state}
        search="Key or description"
        filters={[
          {
            name: "kind",
            label: "Kind",
            options: options(KINDS, (k) => (k === "financial" ? "Financial" : "General")),
          },
        ]}
      />
      {res.ok ? (
        <>
          <DataTable
            base={BASE}
            state={state}
            sorts={SPEC.sorts}
            caption="Settings"
            columns={[
              { label: "Setting", sort: "key" },
              { label: "Value" },
              { label: "Updated", sort: "updated" },
              { label: "" },
            ]}
            rows={pageRows.map((s) => {
              const may = hasPermission(
                session,
                s.financial ? "settings.financial.update" : "settings.update",
              );
              return {
                key: s.key,
                cells: [
                  <span key="k">
                    <span className="font-mono text-xs font-medium">{s.key}</span>
                    {s.financial ? (
                      <>
                        {" "}
                        <Badge value="FINANCIAL" />
                      </>
                    ) : null}
                    {s.description ? (
                      <span className="block text-xs text-slate-500">{s.description}</span>
                    ) : null}
                  </span>,
                  <span key="v" className="font-mono text-xs">
                    {display(s.key, s.value)}
                  </span>,
                  formatDateTime(s.updated_at),
                  s.editable && may && typeof s.value === "number" ? (
                    <ConfirmAction
                      key="e"
                      small
                      label="Edit"
                      title={`Change ${s.key}`}
                      description={`Currently ${display(s.key, s.value)}. The change is recorded in the audit log.`}
                      confirmLabel="Save"
                      tone={s.financial ? "danger" : "primary"}
                      action={updateSetting.bind(null, s.key, s.version)}
                    >
                      <label className="block text-sm">
                        <span className="font-medium">
                          New value{s.key.endsWith("_bps") ? " (basis points, 100 = 1%)" : ""}
                        </span>
                        <input
                          name="value"
                          type="number"
                          min={0}
                          step={1}
                          required
                          defaultValue={s.value}
                          className="mt-1 block w-full rounded-md border border-slate-300 px-3 py-2"
                        />
                      </label>
                    </ConfirmAction>
                  ) : (
                    <span key="e" className="text-xs text-slate-400">
                      {s.editable ? "No permission" : "Read only"}
                    </span>
                  ),
                ],
              };
            })}
            empty={{ title: "No settings", message: "Nothing matches this search." }}
          />
          <Pagination base={BASE} state={state} total={rows.length} />
        </>
      ) : (
        <ErrorState failure={res} retryHref={listHref(BASE, state, { page: state.page })} />
      )}
    </>
  );
}
