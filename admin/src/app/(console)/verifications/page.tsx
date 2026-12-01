import type { Metadata } from "next";
import Link from "next/link";

import { Badge } from "@/components/console/badge";
import { DataTable } from "@/components/console/data-table";
import { ErrorState } from "@/components/console/error-state";
import { ListToolbar, options } from "@/components/console/list-toolbar";
import { PageHeader } from "@/components/layout/page-header";
import { adminGet } from "@/lib/api/admin";
import { requirePermission } from "@/lib/auth/dal";
import { formatDateTime, humanize } from "@/lib/console/format";
import { readList, type ListSpec, type SearchParams } from "@/lib/console/list";
import { verificationQueueSchema } from "@/lib/console/schemas";
import { navItem } from "@/lib/navigation";

export const metadata: Metadata = { title: navItem("verifications").label };

const BASE = "/verifications";
const STATUSES = ["SUBMITTED", "UNDER_REVIEW", "MORE_INFORMATION_REQUIRED", "APPROVED", "REJECTED"] as const;
const SPEC: ListSpec = { filters: { status: STATUSES }, sorts: ["submitted"], defaultSort: "submitted" };

function reviewer(assignedTo: string | null, me: string) {
  if (assignedTo === null) return <span className="text-slate-500">Unassigned</span>;
  if (assignedTo === me) return <span className="font-medium">You</span>;
  return "Another reviewer";
}

/**
 * The verification queue, oldest first. The API pages it with a cursor, so
 * this page moves forward with "Next" and back to the start.
 */
export default async function VerificationsPage({ searchParams }: { searchParams: Promise<SearchParams> }) {
  const item = navItem("verifications");
  const session = await requirePermission(item.permission);
  const params = await searchParams;
  const state = readList(params, SPEC);
  const cursor =
    typeof params.cursor === "string" && /^[A-Za-z0-9_-]{1,200}$/.test(params.cursor) ? params.cursor : "";
  const q = new URLSearchParams({ limit: "25" });
  if (state.filters.status) q.set("status", state.filters.status);
  if (cursor) q.set("cursor", cursor);
  const res = await adminGet(`/api/v1/admin/verifications?${q.toString()}`, verificationQueueSchema);
  const statusQuery = state.filters.status ? `status=${state.filters.status}&` : "";

  return (
    <>
      <PageHeader
        title={item.label}
        description="Oldest first. By default, submissions waiting for a decision."
      />
      <ListToolbar
        base={BASE}
        state={state}
        filters={[{ name: "status", label: "Status", options: options(STATUSES, humanize) }]}
      />
      {res.ok ? (
        <>
          <DataTable
            base={BASE}
            state={state}
            sorts={SPEC.sorts}
            caption="Verification queue"
            columns={[
              { label: "Lawyer" },
              { label: "Attempt" },
              { label: "Status" },
              { label: "Submitted" },
              { label: "Reviewer" },
            ]}
            rows={res.data.items.map((v) => ({
              key: v.id,
              cells: [
                <Link
                  key="n"
                  href={`/verifications/${v.id}`}
                  className="font-medium text-brand-700 hover:underline"
                >
                  {v.display_name}
                </Link>,
                v.attempt_no,
                <Badge key="s" value={v.status} />,
                formatDateTime(v.submitted_at),
                reviewer(v.assigned_to, session.userId),
              ],
            }))}
            empty={{ title: "Nothing waiting", message: "No verifications match this filter." }}
          />
          <nav aria-label="Pagination" className="mt-4 flex justify-end gap-2 text-sm">
            {cursor ? (
              <Link
                href={`${BASE}?${statusQuery}sort=submitted`}
                className="rounded-md border border-slate-300 bg-white px-3 py-1.5 hover:bg-slate-100"
              >
                Back to the start
              </Link>
            ) : null}
            {res.data.next_cursor ? (
              <Link
                href={`${BASE}?${statusQuery}cursor=${encodeURIComponent(res.data.next_cursor)}`}
                className="rounded-md border border-slate-300 bg-white px-3 py-1.5 hover:bg-slate-100"
              >
                Next
              </Link>
            ) : null}
          </nav>
        </>
      ) : (
        <ErrorState failure={res} retryHref={BASE} />
      )}
    </>
  );
}
