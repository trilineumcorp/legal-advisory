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
import { pageOf, paymentSchema } from "@/lib/console/schemas";
import { navItem } from "@/lib/navigation";

export const metadata: Metadata = { title: navItem("payments").label };

const BASE = "/payments";
const STATUSES = ["CREATED", "AUTHORIZED", "CAPTURED", "FAILED", "REFUND_PENDING", "REFUNDED"] as const;
const SPEC: ListSpec = {
  filters: { status: STATUSES, booking_id: "uuid" },
  sorts: ["-created", "created", "-amount", "amount"],
  defaultSort: "-created",
  search: true,
};

export default async function PaymentsPage({ searchParams }: { searchParams: Promise<SearchParams> }) {
  const item = navItem("payments");
  await requirePermission(item.permission);
  const state = readList(await searchParams, SPEC);
  const res = await adminGet(`/api/v1/admin/payments?${apiQuery(state)}`, pageOf(paymentSchema));

  return (
    <>
      <PageHeader
        title={item.label}
        description="Booking payments through Cashfree (older payments may show Razorpay). Card details are never stored here."
      />
      <ListToolbar
        base={BASE}
        state={state}
        search="Order ID or payment ID"
        filters={[{ name: "status", label: "Status", options: options(STATUSES, humanize) }]}
      />
      {res.ok ? (
        <>
          <DataTable
            base={BASE}
            state={state}
            sorts={SPEC.sorts}
            caption="Payments"
            columns={[
              { label: "Order" },
              { label: "Status" },
              { label: "Method" },
              { label: "Amount", sort: "amount", className: "text-right" },
              { label: "Refunded", className: "text-right" },
              { label: "Attempts" },
              { label: "Created", sort: "created" },
              { label: "Booking" },
            ]}
            rows={res.data.items.map((p) => ({
              key: p.id,
              cells: [
                <span key="o" className="font-mono text-xs">
                  <span className="block font-sans text-slate-500">{humanize(p.provider)}</span>
                  {p.provider_order_id}
                  {p.provider_payment_id ? (
                    <span className="block text-slate-500">{p.provider_payment_id}</span>
                  ) : null}
                </span>,
                <span key="s">
                  <Badge value={p.status} />
                  {p.failure_code ? (
                    <span className="block text-xs text-slate-500">{p.failure_code}</span>
                  ) : null}
                </span>,
                humanize(p.method),
                formatMoney(p.amount),
                p.refunded_amount > 0 ? formatMoney(p.refunded_amount) : "—",
                p.failed_attempts > 0 ? `${p.failed_attempts} failed` : "—",
                formatDateTime(p.created_at),
                <Link key="b" href={`/bookings/${p.booking_id}`} className="text-brand-700 underline">
                  Open
                </Link>,
              ],
            }))}
            empty={{ title: "No payments found", message: "Try another search or clear the filters." }}
          />
          <Pagination base={BASE} state={state} total={res.data.total} />
        </>
      ) : (
        <ErrorState failure={res} retryHref={listHref(BASE, state, { page: state.page })} />
      )}
    </>
  );
}
