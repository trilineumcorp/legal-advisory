import type { Metadata } from "next";
import { z } from "zod";

import { Badge } from "@/components/console/badge";
import { ConfirmAction } from "@/components/console/confirm-action";
import { DataTable } from "@/components/console/data-table";
import { ErrorState } from "@/components/console/error-state";
import { Panel } from "@/components/console/facts";
import { ListToolbar, options } from "@/components/console/list-toolbar";
import { Pagination } from "@/components/console/pagination";
import { PageHeader } from "@/components/layout/page-header";
import { adminGet } from "@/lib/api/admin";
import { requirePermission } from "@/lib/auth/dal";
import { formatDateTime, humanize } from "@/lib/console/format";
import { apiQuery, listHref, readList, type ListSpec, type SearchParams } from "@/lib/console/list";
import { pageOf, staffSchema } from "@/lib/console/schemas";
import { navItem } from "@/lib/navigation";

import { deactivateStaff, reactivateStaff, resetStaffMfa, setStaffRoles } from "./actions";
import { CreateStaffForm } from "./create-staff-form";

export const metadata: Metadata = { title: navItem("admin-users").label };

const BASE = "/admin-users";
const STATUSES = ["ACTIVE", "INVITED", "DEACTIVATED"] as const;
const SPEC: ListSpec = {
  filters: { status: STATUSES },
  sorts: ["name", "-name", "created", "-created"],
  defaultSort: "name",
  search: true,
};

/**
 * Staff accounts. The API refuses changes to your own account and removing
 * the last super administrator; this page hides those buttons only for
 * convenience.
 */
export default async function AdminUsersPage({ searchParams }: { searchParams: Promise<SearchParams> }) {
  const item = navItem("admin-users");
  const session = await requirePermission(item.permission);
  const state = readList(await searchParams, SPEC);
  const [res, rolesRes] = await Promise.all([
    adminGet(`/api/v1/admin/staff?${apiQuery(state)}`, pageOf(staffSchema)),
    adminGet("/api/v1/admin/staff/roles", z.object({ roles: z.array(z.string()) })),
  ]);
  const roles = rolesRes.ok ? rolesRes.data.roles : [];

  return (
    <>
      <PageHeader title={item.label} description="Staff who can sign in to this console, with their roles." />
      <div className="space-y-6">
        <Panel
          title="Add a staff member"
          description="They get a temporary password, set up an authenticator app and choose a new password at first sign-in."
        >
          {rolesRes.ok ? (
            <CreateStaffForm roles={roles} />
          ) : (
            <ErrorState failure={rolesRes} retryHref={BASE} />
          )}
        </Panel>

        <div>
          <ListToolbar
            base={BASE}
            state={state}
            search="Name or email"
            filters={[{ name: "status", label: "Status", options: options(STATUSES, humanize) }]}
          />
          {res.ok ? (
            <>
              <DataTable
                base={BASE}
                state={state}
                sorts={SPEC.sorts}
                caption="Staff accounts"
                columns={[
                  { label: "Name", sort: "name" },
                  { label: "Roles" },
                  { label: "Status" },
                  { label: "Authenticator" },
                  { label: "Last sign-in" },
                  { label: "Added", sort: "created" },
                  { label: "Actions" },
                ]}
                rows={res.data.items.map((m) => {
                  const self = m.id === session.userId;
                  return {
                    key: m.id,
                    cells: [
                      <span key="n">
                        <span className="font-medium">{m.full_name}</span>
                        {self ? <span className="text-xs text-slate-500"> (you)</span> : null}
                        <span className="block text-xs text-slate-500">{m.email}</span>
                      </span>,
                      <span key="r" className="flex flex-wrap gap-1">
                        {m.roles.map((r) => (
                          <Badge key={r} value={r} />
                        ))}
                      </span>,
                      <span key="s">
                        <Badge value={m.status} />
                        {m.must_change_password ? (
                          <span className="block text-xs text-slate-500">Temporary password</span>
                        ) : null}
                      </span>,
                      m.mfa_enabled ? "Set up" : "Not set up",
                      formatDateTime(m.last_login_at),
                      formatDateTime(m.invited_at),
                      self ? (
                        <span key="a" className="text-xs text-slate-400">
                          Ask another administrator
                        </span>
                      ) : (
                        <div key="a" className="flex flex-wrap gap-2">
                          {m.status === "DEACTIVATED" ? (
                            <ConfirmAction
                              small
                              label="Reactivate"
                              title={`Reactivate ${m.full_name}?`}
                              description="They can sign in again with their existing password and authenticator."
                              confirmLabel="Reactivate"
                              reason={{ label: "Reason", minLength: 5 }}
                              action={reactivateStaff.bind(null, m.id)}
                            />
                          ) : (
                            <>
                              <ConfirmAction
                                small
                                label="Roles"
                                title={`Roles of ${m.full_name}`}
                                description="Changes take effect at their next request. Choose one to three roles."
                                confirmLabel="Save roles"
                                action={setStaffRoles.bind(null, m.id)}
                              >
                                <fieldset className="space-y-1">
                                  <legend className="sr-only">Roles</legend>
                                  {roles.map((r) => (
                                    <label key={r} className="flex items-center gap-2 text-sm">
                                      <input
                                        type="checkbox"
                                        name="roles"
                                        value={r}
                                        defaultChecked={m.roles.includes(r)}
                                      />{" "}
                                      {r.replaceAll("_", " ").toLowerCase()}
                                    </label>
                                  ))}
                                </fieldset>
                              </ConfirmAction>
                              {m.mfa_enabled ? (
                                <ConfirmAction
                                  small
                                  label="Reset authenticator"
                                  title={`Reset ${m.full_name}'s authenticator?`}
                                  description="Use this when they lost their device. They are signed out and set up a new authenticator at next sign-in."
                                  confirmLabel="Reset"
                                  tone="danger"
                                  reason={{ label: "Reason", minLength: 5 }}
                                  action={resetStaffMfa.bind(null, m.id)}
                                />
                              ) : null}
                              <ConfirmAction
                                small
                                label="Deactivate"
                                title={`Deactivate ${m.full_name}?`}
                                description="They are signed out everywhere and cannot sign in until reactivated."
                                confirmLabel="Deactivate"
                                tone="danger"
                                reason={{ label: "Reason", minLength: 5 }}
                                action={deactivateStaff.bind(null, m.id)}
                              />
                            </>
                          )}
                        </div>
                      ),
                    ],
                  };
                })}
                empty={{ title: "No staff accounts", message: "Nothing matches this search." }}
              />
              <Pagination base={BASE} state={state} total={res.data.total} />
            </>
          ) : (
            <ErrorState failure={res} retryHref={listHref(BASE, state, { page: state.page })} />
          )}
        </div>
      </div>
    </>
  );
}
