import type { Metadata } from "next";
import Link from "next/link";
import { notFound } from "next/navigation";

import { Badge } from "@/components/console/badge";
import { ConfirmAction } from "@/components/console/confirm-action";
import { ErrorState } from "@/components/console/error-state";
import { Facts } from "@/components/console/facts";
import { PageHeader } from "@/components/layout/page-header";
import { adminGet } from "@/lib/api/admin";
import { requirePermission } from "@/lib/auth/dal";
import { hasPermission } from "@/lib/auth/permissions";
import { isUuid } from "@/lib/console/action";
import { formatDateTime, humanize } from "@/lib/console/format";
import { userSchema } from "@/lib/console/schemas";

import { reinstateUser, suspendUser } from "../actions";

export const metadata: Metadata = { title: "User" };

export default async function UserPage({ params }: { params: Promise<{ userId: string }> }) {
  const session = await requirePermission("user.read");
  const { userId } = await params;
  if (!isUuid(userId)) notFound();
  const res = await adminGet(`/api/v1/admin/users/${userId}`, userSchema);
  if (!res.ok && res.status === 404) notFound();
  const manage = hasPermission(session, "user.manage");

  return (
    <>
      <PageHeader
        title={res.ok ? res.data.full_name : "User"}
        description={res.ok ? humanize(res.data.account_type) : undefined}
        actions={
          <Link href="/users" className="text-sm underline">
            Back to users
          </Link>
        }
      />
      {res.ok ? (
        <div className="space-y-6">
          <Facts
            items={[
              ["Status", <Badge key="s" value={res.data.status} />],
              ["Email", res.data.email ?? "—"],
              ["Phone", res.data.phone ?? "—"],
              ["Joined", formatDateTime(res.data.created_at)],
              ["Last sign-in", formatDateTime(res.data.last_login_at)],
              [
                res.data.account_type === "CLIENT" ? "Bookings" : "Lawyer profile",
                res.data.account_type === "CLIENT" ? (
                  <Link
                    key="b"
                    href={`/bookings?client_id=${res.data.id}`}
                    className="text-brand-700 underline"
                  >
                    View their bookings
                  </Link>
                ) : (
                  <Link
                    key="b"
                    href={`/lawyers?q=${encodeURIComponent(res.data.full_name)}`}
                    className="text-brand-700 underline"
                  >
                    Find in Lawyers
                  </Link>
                ),
              ],
            ]}
          />
          {manage ? (
            <section className="rounded-xl border border-slate-200 bg-white p-5">
              <h2 className="text-sm font-semibold">Account access</h2>
              <p className="mt-1 text-sm text-slate-600">
                A suspended account is signed out on every device and cannot sign in until reinstated.
              </p>
              <div className="mt-3">
                {res.data.status === "ACTIVE" ? (
                  <ConfirmAction
                    label="Suspend account"
                    title={`Suspend ${res.data.full_name}?`}
                    description="They will be signed out everywhere and cannot sign in. Their bookings are not changed."
                    confirmLabel="Suspend"
                    tone="danger"
                    reason={{ label: "Reason", minLength: 10 }}
                    action={suspendUser.bind(null, res.data.id)}
                  />
                ) : res.data.status === "SUSPENDED" ? (
                  <ConfirmAction
                    label="Reinstate account"
                    title={`Reinstate ${res.data.full_name}?`}
                    description="They will be able to sign in again."
                    confirmLabel="Reinstate"
                    reason={{ label: "Reason", minLength: 10 }}
                    action={reinstateUser.bind(null, res.data.id)}
                  />
                ) : (
                  <p className="text-sm text-slate-500">No access changes are available for this account.</p>
                )}
              </div>
            </section>
          ) : null}
        </div>
      ) : (
        <ErrorState failure={res} retryHref={`/users/${userId}`} />
      )}
    </>
  );
}
