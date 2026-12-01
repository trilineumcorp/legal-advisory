import type { Metadata } from "next";
import Link from "next/link";
import { notFound } from "next/navigation";

import { Badge } from "@/components/console/badge";
import { ErrorState } from "@/components/console/error-state";
import { Facts, Panel } from "@/components/console/facts";
import { StatusTimeline } from "@/components/console/status-timeline";
import { PageHeader } from "@/components/layout/page-header";
import { adminGet } from "@/lib/api/admin";
import { requirePermission } from "@/lib/auth/dal";
import { hasPermission } from "@/lib/auth/permissions";
import { isUuid } from "@/lib/console/action";
import { formatCount, formatDateTime, humanize } from "@/lib/console/format";
import { lawyerDetailSchema } from "@/lib/console/schemas";
import { reviewActions } from "@/lib/console/verification";

import { LawyerStatusActions } from "../status-actions";

export const metadata: Metadata = { title: "Lawyer" };

export default async function LawyerPage({ params }: { params: Promise<{ lawyerId: string }> }) {
  const session = await requirePermission("lawyer.read");
  const { lawyerId } = await params;
  if (!isUuid(lawyerId)) notFound();
  const res = await adminGet(`/api/v1/admin/lawyers/${lawyerId}`, lawyerDetailSchema);
  if (!res.ok && res.status === 404) notFound();
  if (!res.ok) return <ErrorState failure={res} retryHref={`/lawyers/${lawyerId}`} />;

  const { lawyer: l, verifications, state, history } = res.data;
  const canVerify = hasPermission(session, "lawyer.verify");
  const latest = verifications[0];
  const acts = reviewActions({
    attemptStatus: latest?.status ?? "",
    profileStatus: state.verification_status,
    assignedToMe: false,
    unassigned: true,
    superAdmin: session.roles.includes("SUPER_ADMIN"),
    canVerify,
    canManage: hasPermission(session, "lawyer.manage"),
  });

  return (
    <>
      <PageHeader
        title={l.display_name}
        description={l.city ?? undefined}
        actions={
          <Link href="/lawyers" className="text-sm underline">
            Back to lawyers
          </Link>
        }
      />
      <div className="grid gap-6 lg:grid-cols-3">
        <div className="min-w-0 space-y-6 lg:col-span-2">
          <Facts
            items={[
              ["Verification", <Badge key="v" value={state.verification_status} />],
              ["Returns to when reinstated", state.suspended_from ? humanize(state.suspended_from) : "—"],
              ["Verified", formatDateTime(l.verified_at)],
              ["Enrolment number", l.enrolment_number ?? "—"],
              ["Email", state.account?.email ?? "—"],
              ["Phone", state.account?.phone ?? "—"],
              [
                "Rating",
                l.rating_avg === null
                  ? "No rating yet"
                  : `${l.rating_avg.toFixed(2)} from ${formatCount(l.rating_count)} reviews`,
              ],
              ["Completed consultations", formatCount(l.completed_bookings)],
              [
                "Upcoming consultations",
                <Link
                  key="u"
                  href={`/bookings?lawyer_id=${l.id}&sort=start`}
                  className="text-brand-700 underline"
                >
                  {formatCount(state.upcoming_bookings)}
                </Link>,
              ],
              ["Accepting bookings", l.accepting_bookings ? "Yes" : "No"],
              ["Joined", formatDateTime(l.created_at)],
            ]}
          />
          <Panel title="Submission history">
            {verifications.length === 0 ? (
              <p className="text-sm text-slate-500">Not submitted yet.</p>
            ) : (
              <ul className="divide-y divide-slate-100 text-sm">
                {verifications.map((v) => (
                  <li key={v.id} className="flex flex-wrap items-center justify-between gap-2 py-2.5">
                    <span>
                      <span className="font-medium">Attempt {v.attempt_no}</span>
                      <span className="text-slate-500">
                        {" "}
                        · submitted {formatDateTime(v.submitted_at)}
                        {v.decided_at ? ` · decided ${formatDateTime(v.decided_at)}` : ""}
                      </span>
                    </span>
                    <span className="flex items-center gap-3">
                      <Badge value={v.status} />
                      {canVerify ? (
                        <Link href={`/verifications/${v.id}`} className="text-brand-700 underline">
                          Review
                        </Link>
                      ) : null}
                    </span>
                  </li>
                ))}
              </ul>
            )}
          </Panel>
        </div>
        <aside className="min-w-0 space-y-6">
          {acts.suspend || acts.reinstate ? (
            <Panel
              title="Account status"
              description="Suspended lawyers cannot be found, booked or submit applications."
            >
              <LawyerStatusActions
                lawyer={state}
                suspend={acts.suspend}
                closesReview={acts.suspendClosesReview}
                reinstate={acts.reinstate}
              />
            </Panel>
          ) : null}
          <Panel title="Status history" description="Every change, with who made it, when and why.">
            <StatusTimeline events={history} />
          </Panel>
        </aside>
      </div>
    </>
  );
}
