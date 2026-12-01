import type { Metadata } from "next";
import Link from "next/link";
import { notFound } from "next/navigation";

import { PageHeader } from "@/components/layout/page-header";
import { requirePermission } from "@/lib/auth/dal";
import { navItem } from "@/lib/navigation";
import { loadReview } from "@/lib/reviews/api";
import { moderationActions, reviewStatusLabel } from "@/lib/reviews/types";

import { ModerateForm } from "./moderate-form";

export const metadata: Metadata = { title: "Review" };

function Fact({ label, value }: { label: string; value: string }) {
  return (
    <div>
      <dt className="text-xs text-slate-500">{label}</dt>
      <dd className="text-sm">{value}</dd>
    </div>
  );
}

export default async function Page({ params }: { params: Promise<{ reviewId: string }> }) {
  await requirePermission(navItem("reviews").permission);
  const { reviewId } = await params;
  const r = await loadReview(reviewId);
  if (!r) notFound();
  const actions = moderationActions(r.status, r.open_reports);

  return (
    <>
      <PageHeader
        title={`${r.rating}/5 for ${r.lawyer_name}`}
        description={reviewStatusLabel(r.status)}
        actions={
          <Link href="/reviews" className="text-sm underline">
            Back to reviews
          </Link>
        }
      />
      <div className="space-y-6">
        <section className="rounded-xl border border-slate-200 bg-white p-5">
          <h2 className="mb-3 text-sm font-semibold">Review</h2>
          <p className="text-sm whitespace-pre-wrap">{r.comment ?? "No comment."}</p>
          <dl className="mt-4 grid grid-cols-2 gap-4 sm:grid-cols-3">
            <Fact label="Professionalism" value={`${r.professionalism}/5`} />
            <Fact label="Communication" value={`${r.communication}/5`} />
            <Fact label="Timeliness" value={`${r.timeliness}/5`} />
            <Fact label="Written by" value={r.client_name} />
            <Fact label="Booking" value={r.booking_reference} />
            <Fact label="Written" value={new Date(r.created_at).toUTCString()} />
            {r.edited_at ? <Fact label="Edited" value={new Date(r.edited_at).toUTCString()} /> : null}
          </dl>
        </section>

        <section className="rounded-xl border border-slate-200 bg-white p-5">
          <h2 className="mb-3 text-sm font-semibold">Is it genuine?</h2>
          <dl className="grid grid-cols-2 gap-4 sm:grid-cols-3">
            <Fact label="Client attendance on record" value={r.evidence.client_attended ? "Yes" : "No"} />
            <Fact
              label="Client time in the room"
              value={`${Math.round(r.evidence.client_seconds / 60)} min`}
            />
            <Fact
              label="This client's reviews of this lawyer"
              value={String(r.evidence.reviews_by_client_of_lawyer)}
            />
          </dl>
          <p className="mt-3 text-xs text-slate-500">
            Attendance is recorded for video and audio consultations. Its absence alone does not make a review
            false: the lawyer may not have appeared.
          </p>
        </section>

        <section className="rounded-xl border border-slate-200 bg-white p-5">
          <h2 className="mb-3 text-sm font-semibold">Reports ({r.reports.length})</h2>
          {r.reports.length === 0 ? (
            <p className="text-sm text-slate-500">No reports.</p>
          ) : (
            <ul className="space-y-3">
              {r.reports.map((x) => (
                <li key={x.id} className="text-sm">
                  <p className="font-medium">
                    {x.reason_code} · {x.status}
                  </p>
                  {x.details ? <p className="whitespace-pre-wrap text-slate-700">{x.details}</p> : null}
                </li>
              ))}
            </ul>
          )}
        </section>

        {r.moderation_reason ? (
          <section className="rounded-xl border border-slate-200 bg-white p-5">
            <h2 className="mb-2 text-sm font-semibold">Last decision</h2>
            <p className="text-sm whitespace-pre-wrap">{r.moderation_reason}</p>
          </section>
        ) : null}

        {actions.length > 0 ? <ModerateForm reviewId={r.id} actions={actions} /> : null}
      </div>
    </>
  );
}
