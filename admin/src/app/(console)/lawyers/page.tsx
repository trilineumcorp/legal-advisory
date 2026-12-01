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
import { formatCount, formatDate, humanize } from "@/lib/console/format";
import { apiQuery, listHref, readList, type ListSpec, type SearchParams } from "@/lib/console/list";
import { lawyerSchema, pageOf } from "@/lib/console/schemas";
import { navItem } from "@/lib/navigation";

export const metadata: Metadata = { title: navItem("lawyers").label };

const BASE = "/lawyers";
const STATUSES = [
  "DRAFT",
  "SUBMITTED",
  "UNDER_REVIEW",
  "MORE_INFORMATION_REQUIRED",
  "APPROVED",
  "REJECTED",
  "SUSPENDED",
] as const;
const SPEC: ListSpec = {
  filters: { status: STATUSES },
  sorts: ["-created", "created", "name", "-rating", "-busy"],
  defaultSort: "-created",
  search: true,
};

export default async function LawyersPage({ searchParams }: { searchParams: Promise<SearchParams> }) {
  const item = navItem("lawyers");
  await requirePermission(item.permission);
  const state = readList(await searchParams, SPEC);
  const res = await adminGet(`/api/v1/admin/lawyers?${apiQuery(state)}`, pageOf(lawyerSchema));

  return (
    <>
      <PageHeader title={item.label} description={item.description} />
      <ListToolbar
        base={BASE}
        state={state}
        search="Name, enrolment number or city"
        filters={[{ name: "status", label: "Verification", options: options(STATUSES, humanize) }]}
      />
      {res.ok ? (
        <>
          <DataTable
            base={BASE}
            state={state}
            sorts={SPEC.sorts}
            caption="Lawyers"
            columns={[
              { label: "Name", sort: "name" },
              { label: "City" },
              { label: "Verification" },
              { label: "Rating", sort: "rating" },
              { label: "Completed", sort: "busy" },
              { label: "Joined", sort: "created" },
            ]}
            rows={res.data.items.map((l) => ({
              key: l.id,
              cells: [
                <Link
                  key="n"
                  href={`/lawyers/${l.id}`}
                  className="font-medium text-brand-700 hover:underline"
                >
                  {l.display_name}
                </Link>,
                l.city ?? "—",
                <Badge key="v" value={l.verification_status} />,
                l.rating_avg === null ? "—" : `${l.rating_avg.toFixed(2)} (${formatCount(l.rating_count)})`,
                formatCount(l.completed_bookings),
                formatDate(l.created_at),
              ],
            }))}
            empty={{ title: "No lawyers found", message: "Try another search or clear the filters." }}
          />
          <Pagination base={BASE} state={state} total={res.data.total} />
        </>
      ) : (
        <ErrorState failure={res} retryHref={listHref(BASE, state, { page: state.page })} />
      )}
    </>
  );
}
