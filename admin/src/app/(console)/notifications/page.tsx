import type { Metadata } from "next";

import { Badge } from "@/components/console/badge";
import { DataTable } from "@/components/console/data-table";
import { ErrorState } from "@/components/console/error-state";
import { ListToolbar, options } from "@/components/console/list-toolbar";
import { Pagination } from "@/components/console/pagination";
import { PageHeader } from "@/components/layout/page-header";
import { adminGet } from "@/lib/api/admin";
import { requirePermission } from "@/lib/auth/dal";
import { formatCount, formatDateTime, humanize } from "@/lib/console/format";
import { apiQuery, listHref, readList, type ListSpec, type SearchParams } from "@/lib/console/list";
import { deliveriesSchema } from "@/lib/console/schemas";
import { navItem } from "@/lib/navigation";

export const metadata: Metadata = { title: navItem("notifications").label };

const BASE = "/notifications";
const STATUSES = ["QUEUED", "SENT", "DELIVERED", "FAILED"] as const;
const TYPES = [
  "BOOKING_CREATED",
  "BOOKING_CONFIRMED",
  "BOOKING_REJECTED",
  "BOOKING_RESCHEDULED",
  "BOOKING_REMINDER",
  "NEW_BOOKING",
  "PAYMENT_SUCCESS",
  "PAYMENT_FAILED",
  "REFUND_PROCESSED",
  "CONSULTATION_STARTED",
  "CONSULTATION_COMPLETED",
  "REVIEW_REMINDER",
  "NEW_REVIEW",
  "VERIFICATION_UPDATE",
  "PAYOUT_UPDATE",
] as const;
const SPEC: ListSpec = {
  filters: { status: STATUSES, type: TYPES },
  sorts: ["-created", "created"],
  defaultSort: "-created",
};

/** The push delivery log. Device tokens are never shown; failures carry only a code. */
export default async function NotificationsPage({ searchParams }: { searchParams: Promise<SearchParams> }) {
  const item = navItem("notifications");
  await requirePermission(item.permission);
  const state = readList(await searchParams, SPEC);
  const res = await adminGet(`/api/v1/admin/notifications/deliveries?${apiQuery(state)}`, deliveriesSchema);

  return (
    <>
      <PageHeader title={item.label} description="Push notification deliveries to devices." />
      {res.ok ? (
        <>
          {!res.data.push_configured ? (
            <p className="mb-4 rounded-md bg-amber-50 px-4 py-2 text-sm text-amber-900">
              Push is not configured on this server (FCM_SERVICE_ACCOUNT_JSON); notifications reach the in-app
              inbox only.
            </p>
          ) : null}
          <div className="mb-6 grid grid-cols-2 gap-3 sm:grid-cols-4">
            {STATUSES.map((s) => (
              <div key={s} className="rounded-xl border border-slate-200 bg-white p-4">
                <p className="text-xs text-slate-500">{humanize(s)} · last 24 h</p>
                <p className="mt-1 text-xl font-semibold tabular-nums">
                  {formatCount(res.data.last_24h[s] ?? 0)}
                </p>
              </div>
            ))}
          </div>
          <ListToolbar
            base={BASE}
            state={state}
            filters={[
              { name: "status", label: "Status", options: options(STATUSES, humanize) },
              { name: "type", label: "Type", options: options(TYPES, humanize) },
            ]}
          />
          <DataTable
            base={BASE}
            state={state}
            sorts={SPEC.sorts}
            caption="Deliveries"
            columns={[
              { label: "Type" },
              { label: "Status" },
              { label: "Attempts" },
              { label: "Error" },
              { label: "Queued", sort: "created" },
            ]}
            rows={res.data.page.items.map((d) => ({
              key: d.id,
              cells: [
                humanize(d.type),
                <Badge key="s" value={d.status} />,
                d.attempts,
                d.error ?? "—",
                formatDateTime(d.created_at),
              ],
            }))}
            empty={{ title: "No deliveries", message: "Nothing matches these filters." }}
          />
          <Pagination base={BASE} state={state} total={res.data.page.total} />
        </>
      ) : (
        <ErrorState failure={res} retryHref={listHref(BASE, state, { page: state.page })} />
      )}
    </>
  );
}
