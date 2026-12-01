import type { Metadata } from "next";
import Link from "next/link";

import { Badge } from "@/components/console/badge";
import { DataTable } from "@/components/console/data-table";
import { ErrorState } from "@/components/console/error-state";
import { ListToolbar, options } from "@/components/console/list-toolbar";
import { Pagination } from "@/components/console/pagination";
import { PageHeader } from "@/components/layout/page-header";
import { adminGet } from "@/lib/api/admin";
import { requirePermission } from "@/lib/auth/dal";
import { formatDateTime, formatMoney, humanize } from "@/lib/console/format";
import { apiQuery, listHref, readList, type ListSpec, type SearchParams } from "@/lib/console/list";
import { pageOf, refundSchema } from "@/lib/console/schemas";
import { navItem } from "@/lib/navigation";

export const metadata: Metadata = { title: navItem("refunds").label };

const BASE = "/refunds";
const STATUSES = ["REQUESTED", "INITIATED", "PROCESSED", "FAILED"] as const;
const REASONS = [
  "BOOKING_REFUND",
  "CLIENT_CANCEL",
  "LAWYER_CANCEL",
  "LAWYER_NO_SHOW",
  "ADMIN",
  "LATE_CAPTURE_CONFLICT",
  "AMOUNT_MISMATCH",
  "DUPLICATE_PAYMENT",
  "DISPUTE",
  "TECHNICAL_FAILURE",
] as const;
const SPEC: ListSpec = {
  filters: { status: STATUSES, reason: REASONS },
  sorts: ["-created", "created", "-amount"],
  defaultSort: "-created",
};

export default async function RefundsPage({ searchParams }: { searchParams: Promise<SearchParams> }) {
  const item = navItem("refunds");
  await requirePermission(item.permission);
  const state = readList(await searchParams, SPEC);
  const res = await adminGet(`/api/v1/admin/refunds?${apiQuery(state)}`, pageOf(refundSchema));

  return (
    <>
      <PageHeader
        title={item.label}
        description="Refunds to clients through Cashfree. A failed refund on an older Razorpay payment must be made from the Razorpay dashboard."
      />
      <ListToolbar
        base={BASE}
        state={state}
        filters={[
          { name: "status", label: "Status", options: options(STATUSES, humanize) },
          { name: "reason", label: "Reason", options: options(REASONS, humanize) },
        ]}
      />
      {res.ok ? (
        <>
          <DataTable
            base={BASE}
            state={state}
            sorts={SPEC.sorts}
            caption="Refunds"
            columns={[
              { label: "Amount", sort: "amount", className: "text-right" },
              { label: "Reason" },
              { label: "Status" },
              { label: "Requested", sort: "created" },
              { label: "Processed" },
              { label: "Booking" },
            ]}
            rows={res.data.items.map((r) => ({
              key: r.id,
              cells: [
                formatMoney(r.amount),
                humanize(r.reason_code),
                <span key="s">
                  <Badge value={r.status} />
                  {r.failure_reason ? (
                    <span className="block text-xs text-slate-500">{r.failure_reason}</span>
                  ) : null}
                </span>,
                formatDateTime(r.created_at),
                formatDateTime(r.processed_at),
                <Link key="b" href={`/bookings/${r.booking_id}`} className="text-brand-700 underline">
                  Open
                </Link>,
              ],
            }))}
            empty={{ title: "No refunds found", message: "Try clearing the filters." }}
          />
          <Pagination base={BASE} state={state} total={res.data.total} />
        </>
      ) : (
        <ErrorState failure={res} retryHref={listHref(BASE, state, { page: state.page })} />
      )}
    </>
  );
}
