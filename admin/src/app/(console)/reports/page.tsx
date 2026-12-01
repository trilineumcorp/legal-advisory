import type { Metadata } from "next";

import { DataTable } from "@/components/console/data-table";
import { ErrorState } from "@/components/console/error-state";
import { Panel } from "@/components/console/facts";
import { PageHeader } from "@/components/layout/page-header";
import { adminGet } from "@/lib/api/admin";
import { requirePermission } from "@/lib/auth/dal";
import { formatCount, formatMoney, humanize } from "@/lib/console/format";
import { readList, type SearchParams } from "@/lib/console/list";
import { reportQuery } from "@/lib/console/report";
import { reportSchema } from "@/lib/console/schemas";
import { navItem } from "@/lib/navigation";

export const metadata: Metadata = { title: navItem("reports").label };

const control = "mt-1 rounded-md border border-slate-300 bg-white px-3 py-1.5 text-sm";

function Stat({ label, value, caption }: { label: string; value: string; caption?: string }) {
  return (
    <div className="rounded-xl border border-slate-200 bg-white p-5">
      <p className="text-sm text-slate-500">{label}</p>
      <p className="mt-2 text-2xl font-semibold tabular-nums">{value}</p>
      {caption ? <p className="mt-1 text-xs text-slate-500">{caption}</p> : null}
    </div>
  );
}

/** Totals for a period, from the ledger and the bookings. Defaults to the last 30 days. */
export default async function ReportsPage({ searchParams }: { searchParams: Promise<SearchParams> }) {
  const item = navItem("reports");
  await requirePermission(item.permission);
  const period = reportQuery(await searchParams);
  const res = await adminGet(
    `/api/v1/admin/reports/summary${period.qs ? `?${period.qs}` : ""}`,
    reportSchema,
  );

  return (
    <>
      <PageHeader
        title={item.label}
        description="Platform totals for a period. Dates are in India time and inclusive."
      />
      <form method="get" action="/reports" className="mb-6 flex flex-wrap items-end gap-3">
        <label className="flex flex-col text-xs font-medium text-slate-600">
          From
          <input
            type="date"
            name="from"
            defaultValue={res.ok ? res.data.from : period.from}
            className={control}
          />
        </label>
        <label className="flex flex-col text-xs font-medium text-slate-600">
          To
          <input type="date" name="to" defaultValue={res.ok ? res.data.to : period.to} className={control} />
        </label>
        <button
          type="submit"
          className="rounded-md bg-brand-700 px-4 py-1.5 text-sm font-medium text-white hover:bg-brand-900"
        >
          Show
        </button>
        {res.ok ? (
          <a
            href={`/reports/export?from=${res.data.from}&to=${res.data.to}`}
            className="rounded-md border border-slate-300 bg-white px-4 py-1.5 text-sm font-medium hover:bg-slate-100"
            download
          >
            Download CSV
          </a>
        ) : null}
      </form>
      {res.ok ? (
        <div className="space-y-6">
          <div className="grid grid-cols-1 gap-4 sm:grid-cols-2 xl:grid-cols-3">
            <Stat
              label="Gross booking value"
              value={formatMoney(res.data.gmv)}
              caption="Paid consultations settled in the period"
            />
            <Stat
              label="Platform revenue"
              value={formatMoney(res.data.revenue)}
              caption="Fees, net of refund adjustments"
            />
            <Stat
              label="Refunds"
              value={formatMoney(res.data.refunds)}
              caption={`${formatCount(res.data.refund_count)} processed`}
            />
            <Stat
              label="Paid out to lawyers"
              value={formatMoney(res.data.paid_out)}
              caption="Completed payouts"
            />
            <Stat
              label="New accounts"
              value={formatCount(res.data.new_users)}
              caption="Clients and lawyers"
            />
          </div>
          <Panel title="Bookings created, by status">
            <DataTable
              base="/reports"
              state={readList({}, { sorts: ["status"], defaultSort: "status" })}
              sorts={[]}
              caption="Bookings by status"
              columns={[{ label: "Status" }, { label: "Bookings", className: "text-right" }]}
              rows={Object.entries(res.data.bookings_by_status)
                .sort(([, a], [, b]) => b - a)
                .map(([status, n]) => ({ key: status, cells: [humanize(status), formatCount(n)] }))}
              empty={{ title: "No bookings", message: "No bookings were created in this period." }}
            />
          </Panel>
        </div>
      ) : (
        <ErrorState failure={res} retryHref="/reports" />
      )}
    </>
  );
}
