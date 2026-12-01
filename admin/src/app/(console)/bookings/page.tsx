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
import { bookingSchema, pageOf } from "@/lib/console/schemas";
import { navItem } from "@/lib/navigation";

export const metadata: Metadata = { title: navItem("bookings").label };

const BASE = "/bookings";
const STATUSES = [
  "PENDING",
  "PAYMENT_PENDING",
  "CONFIRMED",
  "ACCEPTED",
  "RESCHEDULE_REQUESTED",
  "IN_PROGRESS",
  "COMPLETED",
  "REJECTED",
  "CANCELLED",
  "NO_SHOW",
  "REFUND_PENDING",
  "REFUNDED",
] as const;
const SPEC: ListSpec = {
  filters: { status: STATUSES, from: "date", to: "date", lawyer_id: "uuid", client_id: "uuid" },
  sorts: ["-created", "created", "-start", "start", "-total"],
  defaultSort: "-created",
  search: true,
};

export default async function BookingsPage({ searchParams }: { searchParams: Promise<SearchParams> }) {
  const item = navItem("bookings");
  await requirePermission(item.permission);
  const state = readList(await searchParams, SPEC);
  const res = await adminGet(`/api/v1/admin/bookings?${apiQuery(state)}`, pageOf(bookingSchema));

  return (
    <>
      <PageHeader title={item.label} description="Consultation bookings. Dates are in India time." />
      <ListToolbar
        base={BASE}
        state={state}
        search="Booking reference"
        filters={[{ name: "status", label: "Status", options: options(STATUSES, humanize) }]}
        dates={[
          { name: "from", label: "Starts from" },
          { name: "to", label: "Starts until" },
        ]}
      />
      {state.filters.lawyer_id || state.filters.client_id ? (
        <p className="mb-3 text-sm text-slate-600">
          Showing one {state.filters.lawyer_id ? "lawyer" : "client"}&apos;s bookings.{" "}
          <Link
            href={listHref(BASE, state, { filters: { lawyer_id: "", client_id: "" } })}
            className="underline"
          >
            Show all
          </Link>
        </p>
      ) : null}
      {res.ok ? (
        <>
          <DataTable
            base={BASE}
            state={state}
            sorts={SPEC.sorts}
            caption="Bookings"
            columns={[
              { label: "Reference" },
              { label: "Client" },
              { label: "Lawyer" },
              { label: "Starts", sort: "start" },
              { label: "Mode" },
              { label: "Status" },
              { label: "Total", sort: "total", className: "text-right" },
              { label: "Booked", sort: "created" },
            ]}
            rows={res.data.items.map((b) => ({
              key: b.id,
              cells: [
                <Link
                  key="r"
                  href={`/bookings/${b.id}`}
                  className="font-mono text-xs font-medium text-brand-700 hover:underline"
                >
                  {b.reference}
                </Link>,
                b.client_name,
                b.lawyer_name,
                formatDateTime(b.start_at),
                humanize(b.mode),
                <Badge key="s" value={b.status} />,
                formatMoney(b.total),
                formatDateTime(b.created_at),
              ],
            }))}
            empty={{ title: "No bookings found", message: "Try another search or clear the filters." }}
          />
          <Pagination base={BASE} state={state} total={res.data.total} />
        </>
      ) : (
        <ErrorState failure={res} retryHref={listHref(BASE, state, { page: state.page })} />
      )}
    </>
  );
}
