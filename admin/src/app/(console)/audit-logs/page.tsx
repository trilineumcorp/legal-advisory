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
import { auditSchema, pageOf } from "@/lib/console/schemas";
import { navItem } from "@/lib/navigation";

export const metadata: Metadata = { title: navItem("audit-logs").label };

const BASE = "/audit-logs";
const OUTCOMES = ["SUCCESS", "DENIED", "FAILURE"] as const;
const SPEC: ListSpec = {
  filters: {
    action: "code",
    resource_type: "code",
    resource_id: "uuid",
    actor_id: "uuid",
    outcome: OUTCOMES,
    from: "date",
    to: "date",
  },
  sorts: ["-occurred", "occurred"],
  defaultSort: "-occurred",
};

function changes(value: unknown) {
  if (value === null || value === undefined) return "—";
  const text = JSON.stringify(value, null, 2);
  if (text === "{}") return "—";
  return (
    <details>
      <summary className="cursor-pointer text-xs text-brand-700">Show</summary>
      <pre className="mt-1 max-h-60 max-w-md overflow-auto rounded bg-slate-50 p-2 text-xs">{text}</pre>
    </details>
  );
}

/**
 * The audit log: who did what to which record. Defaults to the last 30 days
 * (a search may span at most a year). IP addresses are not shown.
 */
export default async function AuditLogsPage({ searchParams }: { searchParams: Promise<SearchParams> }) {
  const item = navItem("audit-logs");
  await requirePermission(item.permission);
  const state = readList(await searchParams, SPEC);
  const res = await adminGet(`/api/v1/admin/audit-logs?${apiQuery(state)}`, pageOf(auditSchema));

  return (
    <>
      <PageHeader
        title={item.label}
        description="Every change and sensitive read, newest first. Defaults to the last 30 days."
      />
      <ListToolbar
        base={BASE}
        state={state}
        text={[
          { name: "action", label: "Action starts with", placeholder: "payout." },
          { name: "resource_type", label: "Resource type", placeholder: "booking" },
          { name: "resource_id", label: "Resource ID" },
          { name: "actor_id", label: "Actor ID" },
        ]}
        filters={[{ name: "outcome", label: "Outcome", options: options(OUTCOMES, humanize) }]}
        dates={[
          { name: "from", label: "From" },
          { name: "to", label: "To" },
        ]}
      />
      {res.ok ? (
        <>
          <DataTable
            base={BASE}
            state={state}
            sorts={SPEC.sorts}
            caption="Audit log"
            columns={[
              { label: "When", sort: "occurred" },
              { label: "Action" },
              { label: "Actor" },
              { label: "Resource" },
              { label: "Outcome" },
              { label: "Reason" },
              { label: "Changes" },
            ]}
            rows={res.data.items.map((e) => ({
              key: e.id,
              cells: [
                formatDateTime(e.occurred_at),
                <span key="a" className="font-mono text-xs">
                  {e.action}
                </span>,
                e.actor_id ? (
                  <Link
                    key="u"
                    href={listHref(BASE, state, { filters: { actor_id: e.actor_id } })}
                    className="text-xs"
                  >
                    <span className="font-mono text-brand-700 underline">{e.actor_id.slice(0, 8)}</span>
                    {e.actor_roles.length > 0 ? (
                      <span className="block text-slate-500">{e.actor_roles.join(", ")}</span>
                    ) : null}
                  </Link>
                ) : (
                  <span key="u" className="text-xs text-slate-500">
                    System
                  </span>
                ),
                e.resource_type ? (
                  <span key="r" className="text-xs">
                    {e.resource_type}
                    {e.resource_id ? (
                      <Link
                        href={listHref(BASE, state, {
                          filters: { resource_type: e.resource_type, resource_id: e.resource_id },
                        })}
                        className="block font-mono text-brand-700 underline"
                      >
                        {e.resource_id.slice(0, 8)}
                      </Link>
                    ) : null}
                  </span>
                ) : (
                  "—"
                ),
                <Badge key="o" value={e.outcome} />,
                e.reason ?? "—",
                changes(e.changes),
              ],
            }))}
            empty={{ title: "No entries", message: "Nothing matches these filters in this period." }}
          />
          <Pagination base={BASE} state={state} total={res.data.total} />
        </>
      ) : (
        <ErrorState failure={res} retryHref={listHref(BASE, state, { page: state.page })} />
      )}
    </>
  );
}
