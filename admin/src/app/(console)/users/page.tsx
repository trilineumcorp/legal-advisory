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
import { pageOf, userSchema } from "@/lib/console/schemas";
import { navItem } from "@/lib/navigation";

export const metadata: Metadata = { title: navItem("users").label };

const BASE = "/users";
const STATUSES = ["ACTIVE", "SUSPENDED", "PENDING_DELETION", "DELETED"] as const;
const SPEC: ListSpec = {
  filters: { type: ["CLIENT", "LAWYER"], status: STATUSES },
  sorts: ["-created", "created", "name", "-name", "-last_login"],
  defaultSort: "-created",
  search: true,
};

export default async function UsersPage({ searchParams }: { searchParams: Promise<SearchParams> }) {
  const item = navItem("users");
  await requirePermission(item.permission);
  const state = readList(await searchParams, SPEC);
  const res = await adminGet(`/api/v1/admin/users?${apiQuery(state)}`, pageOf(userSchema));

  return (
    <>
      <PageHeader
        title={item.label}
        description="Client and lawyer accounts. Staff accounts are under Admin users."
      />
      <ListToolbar
        base={BASE}
        state={state}
        search="Name, email or phone"
        filters={[
          { name: "type", label: "Type", options: options(["CLIENT", "LAWYER"], humanize) },
          { name: "status", label: "Status", options: options(STATUSES, humanize) },
        ]}
      />
      {res.ok ? (
        <>
          <DataTable
            base={BASE}
            state={state}
            sorts={SPEC.sorts}
            caption="Users"
            columns={[
              { label: "Name", sort: "name" },
              { label: "Contact" },
              { label: "Type" },
              { label: "Status" },
              { label: "Joined", sort: "created" },
              { label: "Last sign-in", sort: "last_login" },
            ]}
            rows={res.data.items.map((u) => ({
              key: u.id,
              cells: [
                <Link key="n" href={`/users/${u.id}`} className="font-medium text-brand-700 hover:underline">
                  {u.full_name}
                </Link>,
                <span key="c" className="text-slate-600">
                  {u.email ?? u.phone ?? "—"}
                </span>,
                humanize(u.account_type),
                <Badge key="s" value={u.status} />,
                formatDateTime(u.created_at),
                formatDateTime(u.last_login_at),
              ],
            }))}
            empty={{ title: "No users found", message: "Try another search or clear the filters." }}
          />
          <Pagination base={BASE} state={state} total={res.data.total} />
        </>
      ) : (
        <ErrorState failure={res} retryHref={listHref(BASE, state, { page: state.page })} />
      )}
    </>
  );
}
