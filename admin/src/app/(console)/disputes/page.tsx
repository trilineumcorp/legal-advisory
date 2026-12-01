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
import { disputeListItemSchema, pageOf } from "@/lib/console/schemas";
import { DISPUTE_STATUSES, disputeReason, outcomeLabel } from "@/lib/console/support";
import { navItem } from "@/lib/navigation";

export const metadata: Metadata = { title: navItem("disputes").label };

const BASE = "/disputes";
const STATUSES = ["ALL_OPEN", ...DISPUTE_STATUSES] as const;
const SPEC: ListSpec = {
  filters: { status: STATUSES },
  sorts: ["created", "-created"],
  defaultSort: "created",
};

/**
 * Booking disputes, oldest first. Each opens its support ticket, where the
 * dispute is reviewed and decided. The lawyer's earnings for an open
 * dispute's booking are held.
 */
export default async function DisputesPage({ searchParams }: { searchParams: Promise<SearchParams> }) {
  const item = navItem("disputes");
  await requirePermission(item.permission);
  const params = await searchParams;
  const state = readList(params.status === undefined ? { ...params, status: "ALL_OPEN" } : params, SPEC);
  const res = await adminGet(`/api/v1/admin/disputes?${apiQuery(state)}`, pageOf(disputeListItemSchema));

  return (
    <>
      <PageHeader
        title={item.label}
        description="Clients' disputes about bookings, oldest first. Open one to review it and decide."
      />
      <ListToolbar
        base={BASE}
        state={state}
        filters={[
          {
            name: "status",
            label: "Status",
            options: options(STATUSES, (s) => (s === "ALL_OPEN" ? "Open or under review" : humanize(s))),
          },
        ]}
      />
      {res.ok ? (
        <>
          <DataTable
            base={BASE}
            state={state}
            sorts={SPEC.sorts}
            caption="Disputes"
            columns={[
              { label: "Ticket" },
              { label: "Reason" },
              { label: "Client asks for" },
              { label: "Status" },
              { label: "Lawyer responded" },
              { label: "Decision" },
              { label: "Opened", sort: "created" },
            ]}
            rows={res.data.items.map((d) => ({
              key: d.id,
              cells: [
                <Link
                  key="t"
                  href={`/support/${d.ticket_id}`}
                  className="font-mono text-xs font-medium text-brand-700 hover:underline"
                >
                  {d.ticket_reference}
                </Link>,
                disputeReason(d.reason),
                outcomeLabel(d.requested_outcome),
                <Badge key="s" value={d.status} />,
                d.lawyer_responded ? "Yes" : "Not yet",
                d.outcome
                  ? `${outcomeLabel(d.outcome)}${d.refund_amount > 0 ? ` · ${formatMoney(d.refund_amount)}` : ""}`
                  : "—",
                formatDateTime(d.created_at),
              ],
            }))}
            empty={{ title: "No disputes", message: "Nothing matches this filter." }}
          />
          <Pagination base={BASE} state={state} total={res.data.total} />
        </>
      ) : (
        <ErrorState failure={res} retryHref={listHref(BASE, state, { page: state.page })} />
      )}
    </>
  );
}
