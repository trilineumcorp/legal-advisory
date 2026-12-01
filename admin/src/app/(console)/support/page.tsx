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
import { formatDateTime, humanize } from "@/lib/console/format";
import { apiQuery, listHref, readList, type ListSpec, type SearchParams } from "@/lib/console/list";
import { pageOf, ticketSchema, type Ticket } from "@/lib/console/schemas";
import { TICKET_CATEGORIES, TICKET_PRIORITIES, TICKET_STATUSES } from "@/lib/console/support";
import { navItem } from "@/lib/navigation";

export const metadata: Metadata = { title: navItem("support").label };

const BASE = "/support";
const STATUSES = ["ALL_OPEN", ...TICKET_STATUSES] as const;
const ASSIGNEES = ["me", "unassigned"] as const;
const KINDS = ["DISPUTE", "TICKET"] as const;
const SPEC: ListSpec = {
  filters: {
    status: STATUSES,
    priority: TICKET_PRIORITIES,
    category: TICKET_CATEGORIES,
    assignee: ASSIGNEES,
    kind: KINDS,
  },
  sorts: ["-created", "created", "priority", "sla", "-updated"],
  defaultSort: "priority",
  search: true,
};

/** Whether the first response is late (judged when the page is rendered). */
function responseOverdue(t: Ticket): boolean {
  return !t.first_response_at && t.sla_due_at !== null && Date.parse(t.sla_due_at) < Date.now();
}

/** The support queue: tickets from clients and lawyers, and booking disputes. */
export default async function SupportPage({ searchParams }: { searchParams: Promise<SearchParams> }) {
  const item = navItem("support");
  await requirePermission(item.permission);
  const state = readList(await searchParams, SPEC);
  const res = await adminGet(`/api/v1/admin/support/tickets?${apiQuery(state)}`, pageOf(ticketSchema));

  return (
    <>
      <PageHeader
        title={item.label}
        description="Tickets from clients and lawyers, including booking disputes. Highest priority first."
        actions={
          <span className="flex gap-3 text-sm">
            <Link
              href={listHref(BASE, state, { filters: { assignee: "me", status: "ALL_OPEN" } })}
              className="underline"
            >
              My open tickets
            </Link>
            <Link href="/disputes" className="underline">
              Disputes
            </Link>
          </span>
        }
      />
      <ListToolbar
        base={BASE}
        state={state}
        search="Reference or subject"
        filters={[
          {
            name: "status",
            label: "Status",
            options: options(STATUSES, (s) => (s === "ALL_OPEN" ? "All open" : humanize(s))),
          },
          { name: "priority", label: "Priority", options: options(TICKET_PRIORITIES, humanize) },
          { name: "category", label: "Category", options: options(TICKET_CATEGORIES, humanize) },
          {
            name: "assignee",
            label: "Assignee",
            options: options(ASSIGNEES, (a) => (a === "me" ? "Me" : "Unassigned")),
          },
          {
            name: "kind",
            label: "Type",
            options: options(KINDS, (k) => (k === "DISPUTE" ? "Disputes" : "Other tickets")),
          },
        ]}
      />
      {res.ok ? (
        <>
          <DataTable
            base={BASE}
            state={state}
            sorts={SPEC.sorts}
            caption="Support tickets"
            columns={[
              { label: "Ticket" },
              { label: "From" },
              { label: "Category" },
              { label: "Priority", sort: "priority" },
              { label: "Status" },
              { label: "Assignee" },
              { label: "Response due", sort: "sla" },
              { label: "Last activity", sort: "updated" },
            ]}
            rows={res.data.items.map((t) => {
              const overdue = responseOverdue(t);
              return {
                key: t.id,
                cells: [
                  <Link
                    key="t"
                    href={`/support/${t.id}`}
                    className="font-medium text-brand-700 hover:underline"
                  >
                    <span className="flex items-center gap-2 font-mono text-xs">
                      {t.reference}
                      {t.has_dispute ? <Badge value="DISPUTE" tone="red" /> : null}
                    </span>
                    {t.subject}
                  </Link>,
                  <span key="f">
                    {t.requester_name}
                    <span className="block text-xs text-slate-500">{humanize(t.requester_type)}</span>
                  </span>,
                  humanize(t.category),
                  <Badge key="p" value={t.priority} />,
                  <Badge key="s" value={t.status} />,
                  t.assignee_name ?? <span className="text-slate-400">Unassigned</span>,
                  t.first_response_at ? (
                    "Answered"
                  ) : (
                    <span key="d" className={overdue ? "font-medium text-red-700" : undefined}>
                      {formatDateTime(t.sla_due_at)}
                      {overdue ? " (overdue)" : ""}
                    </span>
                  ),
                  formatDateTime(t.last_activity_at),
                ],
              };
            })}
            empty={{ title: "No tickets", message: "Nothing matches these filters." }}
          />
          <Pagination base={BASE} state={state} total={res.data.total} />
        </>
      ) : (
        <ErrorState failure={res} retryHref={listHref(BASE, state, { page: state.page })} />
      )}
    </>
  );
}
