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
import { formatBytes, formatDateTime, humanize } from "@/lib/console/format";
import { apiQuery, listHref, readList, type ListSpec, type SearchParams } from "@/lib/console/list";
import { documentSchema, pageOf } from "@/lib/console/schemas";
import { navItem } from "@/lib/navigation";

export const metadata: Metadata = { title: navItem("documents").label };

const BASE = "/documents";
const STATUSES = ["PENDING_UPLOAD", "UPLOADED", "SCANNING", "AVAILABLE", "QUARANTINED", "DELETED"] as const;
const CONTEXTS = ["BOOKING", "MESSAGE", "SUPPORT_TICKET"] as const;
const SPEC: ListSpec = {
  filters: { status: STATUSES, context: CONTEXTS, booking_id: "uuid" },
  sorts: ["-created", "created", "-size"],
  defaultSort: "-created",
};

/**
 * Metadata of shared documents, mainly for spotting quarantined files. File
 * names are not shown (they can describe a legal matter) and files cannot be
 * opened here.
 */
export default async function DocumentsPage({ searchParams }: { searchParams: Promise<SearchParams> }) {
  const item = navItem("documents");
  await requirePermission(item.permission);
  const state = readList(await searchParams, SPEC);
  const res = await adminGet(`/api/v1/admin/documents?${apiQuery(state)}`, pageOf(documentSchema));

  return (
    <>
      <PageHeader
        title={item.label}
        description="Documents shared in bookings: type, size and virus-scan status. Names and contents are not shown."
      />
      <ListToolbar
        base={BASE}
        state={state}
        filters={[
          { name: "status", label: "Status", options: options(STATUSES, humanize) },
          { name: "context", label: "Shared in", options: options(CONTEXTS, humanize) },
        ]}
      />
      {res.ok ? (
        <>
          <DataTable
            base={BASE}
            state={state}
            sorts={SPEC.sorts}
            caption="Documents"
            columns={[
              { label: "Type" },
              { label: "Size", sort: "size" },
              { label: "Shared in" },
              { label: "Status" },
              { label: "Scan" },
              { label: "Uploaded", sort: "created" },
              { label: "Booking" },
            ]}
            rows={res.data.items.map((d) => ({
              key: d.id,
              cells: [
                d.content_type,
                formatBytes(d.size_bytes),
                humanize(d.context),
                <Badge key="s" value={d.status} />,
                d.scan_result ?? "—",
                formatDateTime(d.created_at),
                d.booking_id ? (
                  <Link key="b" href={`/bookings/${d.booking_id}`} className="text-brand-700 underline">
                    Open
                  </Link>
                ) : (
                  "—"
                ),
              ],
            }))}
            empty={{ title: "No documents found", message: "Try clearing the filters." }}
          />
          <Pagination base={BASE} state={state} total={res.data.total} />
        </>
      ) : (
        <ErrorState failure={res} retryHref={listHref(BASE, state, { page: state.page })} />
      )}
    </>
  );
}
