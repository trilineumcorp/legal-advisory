import type { Metadata } from "next";
import Link from "next/link";
import { notFound } from "next/navigation";
import type { ReactNode } from "react";

import { Badge } from "@/components/console/badge";
import { ConfirmAction } from "@/components/console/confirm-action";
import { ErrorState } from "@/components/console/error-state";
import { Panel } from "@/components/console/facts";
import { StatusTimeline } from "@/components/console/status-timeline";
import { PageHeader } from "@/components/layout/page-header";
import { adminGet } from "@/lib/api/admin";
import { requirePermission } from "@/lib/auth/dal";
import { hasPermission } from "@/lib/auth/permissions";
import { isUuid } from "@/lib/console/action";
import { formatBytes, formatDate, formatDateTime, formatMoney, humanize } from "@/lib/console/format";
import { verificationSchema, type Application, type Verification } from "@/lib/console/schemas";
import { CHECKLIST, reviewActions, weekdayName, yearsSince } from "@/lib/console/verification";

import { LawyerStatusActions } from "../../lawyers/status-actions";
import { approve, documentLink, reject, requestInformation, startReview } from "../actions";
import { DocumentLink } from "../document-link";

export const metadata: Metadata = { title: "Verification review" };

type Profile = NonNullable<Application["profile"]>;

/** Labelled values inside a panel. */
function Fields({ items }: { items: [string, ReactNode][] }) {
  return (
    <dl className="grid grid-cols-1 gap-x-6 gap-y-4 sm:grid-cols-2">
      {items.map(([label, value]) => (
        <div key={label} className="min-w-0">
          <dt className="text-xs font-medium text-slate-500">{label}</dt>
          <dd className="mt-0.5 text-sm break-words text-slate-900">{value ?? "—"}</dd>
        </div>
      ))}
    </dl>
  );
}

function Chips({ values, empty = "—" }: { values: string[]; empty?: string }) {
  if (values.length === 0) return <>{empty}</>;
  return (
    <span className="flex flex-wrap gap-1.5">
      {values.map((v) => (
        <span key={v} className="rounded-md bg-slate-100 px-2 py-0.5 text-xs text-slate-700">
          {v}
        </span>
      ))}
    </span>
  );
}

const notes = (
  <label className="block text-sm">
    <span className="font-medium">Internal note (optional, staff only)</span>
    <textarea
      name="internal_notes"
      maxLength={2000}
      rows={2}
      className="mt-1 block w-full rounded-md border border-slate-300 px-3 py-2"
    />
  </label>
);

function PersonalSection({ v, p }: { v: Verification; p: Profile | null }) {
  const account = v.lawyer.account;
  return (
    <Panel title="Personal information">
      <Fields
        items={[
          ["Name on the application", p?.personal.display_name ?? v.lawyer.display_name],
          ["Gender", humanize(p?.personal.gender)],
          ["Email", account?.email ?? "—"],
          ["Phone", account?.phone ?? "—"],
          ["Account", account ? <Badge key="a" value={account.status} /> : "—"],
          ["Member since", formatDate(account?.joined_at ?? v.lawyer.created_at)],
        ]}
      />
    </Panel>
  );
}

function ProfessionalSection({ p }: { p: Profile }) {
  const office = p.office?.address;
  return (
    <Panel title="Professional information">
      <div className="space-y-5">
        {p.professional.headline ? (
          <p className="text-base font-medium text-slate-900">{p.professional.headline}</p>
        ) : null}
        {p.professional.bio ? (
          <p className="text-sm leading-6 whitespace-pre-wrap text-slate-700">{p.professional.bio}</p>
        ) : null}
        <Fields
          items={[
            ["Experience", `${p.professional.experience_years} years`],
            ["Consultation types", <Chips key="m" values={p.consultation_modes.map(humanize)} />],
            [
              "Languages",
              <Chips
                key="l"
                values={p.languages.map((l) =>
                  l.proficiency
                    ? `${l.code.toUpperCase()} · ${humanize(l.proficiency)}`
                    : l.code.toUpperCase(),
                )}
              />,
            ],
            ["States of practice", <Chips key="s" values={p.jurisdiction.practice_states} />],
            ["Courts", <Chips key="c" values={p.jurisdiction.courts} />],
            [
              "Office",
              office
                ? [office.line1, office.line2, `${office.city}, ${office.state} ${office.postal_code}`]
                    .filter(Boolean)
                    .join(", ")
                : "No office (online only)",
            ],
          ]}
        />
        <div>
          <h3 className="text-xs font-medium text-slate-500">Education</h3>
          {p.professional.education.length === 0 ? (
            <p className="mt-0.5 text-sm">—</p>
          ) : (
            <ul className="mt-1 space-y-1 text-sm">
              {p.professional.education.map((e) => (
                <li key={`${e.degree}-${e.institution}-${e.year}`}>
                  <span className="font-medium">{e.degree}</span>, {e.institution}{" "}
                  <span className="text-slate-500">({e.year})</span>
                </li>
              ))}
            </ul>
          )}
        </div>
      </div>
    </Panel>
  );
}

function EnrolmentSection({ p, now }: { p: Profile; now: Date }) {
  const e = p.bar_enrolment;
  const years = yearsSince(e.enrolment_date, now);
  return (
    <Panel
      title="Enrolment information"
      description="Check these against the State Bar Council roll and the enrolment certificate."
    >
      <Fields
        items={[
          ["Bar Council", humanize(e.bar_council_state)],
          [
            "Enrolment number",
            e.enrolment_number ? <span className="font-mono">{e.enrolment_number}</span> : "Missing",
          ],
          ["Enrolment date", formatDate(e.enrolment_date)],
          ["Years since enrolment", years === null ? "—" : String(years)],
        ]}
      />
      {years !== null && years < p.professional.experience_years ? (
        <p className="mt-3 rounded-md bg-amber-50 px-3 py-2 text-sm text-amber-900">
          The stated experience ({p.professional.experience_years} years) is longer than the time since
          enrolment.
        </p>
      ) : null}
    </Panel>
  );
}

function PracticeAreasSection({ p }: { p: Profile }) {
  return (
    <Panel title="Practice areas">
      {p.practice_areas.length === 0 ? (
        <p className="text-sm text-slate-500">None given.</p>
      ) : (
        <ul className="grid gap-2 sm:grid-cols-2">
          {p.practice_areas.map((a) => (
            <li
              key={a.category.id}
              className="flex items-center justify-between gap-2 rounded-lg border border-slate-200 px-3 py-2 text-sm"
            >
              <span className="font-medium">{a.category.name}</span>
              <span className="flex items-center gap-2 text-xs text-slate-500">
                {a.years_experience === null ? null : `${a.years_experience} yrs`}
                {a.is_primary ? <Badge value="PRIMARY" tone="blue" /> : null}
              </span>
            </li>
          ))}
        </ul>
      )}
    </Panel>
  );
}

function ApplicationSection({ v }: { v: Verification }) {
  const { services, availability } = v.application;
  return (
    <Panel
      title="Application"
      description={`Attempt ${v.attempt_no}, as submitted on ${formatDateTime(v.submitted_at)}. The lawyer's profile may have changed since.`}
    >
      <div className="space-y-5">
        <div>
          <h3 className="text-xs font-medium text-slate-500">Services and fees</h3>
          {services.length === 0 ? (
            <p className="mt-1 text-sm">None.</p>
          ) : (
            <table className="mt-1 w-full text-sm">
              <caption className="sr-only">Services</caption>
              <tbody className="divide-y divide-slate-100">
                {services.map((s) => (
                  <tr key={s.id}>
                    <td className="py-1.5 pr-3">{s.title}</td>
                    <td className="py-1.5 pr-3 text-slate-500">
                      {humanize(s.mode)} · {s.duration_minutes} min
                    </td>
                    <td className="py-1.5 text-right tabular-nums">{formatMoney(s.price.amount)}</td>
                  </tr>
                ))}
              </tbody>
            </table>
          )}
        </div>
        <div>
          <h3 className="text-xs font-medium text-slate-500">Weekly availability</h3>
          {availability.length === 0 ? (
            <p className="mt-1 text-sm">None.</p>
          ) : (
            <ul className="mt-1 grid gap-x-6 text-sm sm:grid-cols-2">
              {availability.map((a) => (
                <li key={`${a.weekday}-${a.start}`} className="flex justify-between py-0.5">
                  <span>{weekdayName(a.weekday)}</span>
                  <span className="text-slate-600 tabular-nums">
                    {a.start}–{a.end}
                  </span>
                </li>
              ))}
            </ul>
          )}
        </div>
      </div>
    </Panel>
  );
}

function DocumentsSection({ v }: { v: Verification }) {
  return (
    <Panel
      title="Documents"
      description="Private files. Opening one asks for a reason; every opening is audited and the link expires in minutes."
    >
      {v.documents.length === 0 ? (
        <p className="text-sm text-slate-500">No documents were attached to this attempt.</p>
      ) : (
        <ul className="divide-y divide-slate-100">
          {v.documents.map((d) => (
            <li key={d.id} className="flex flex-wrap items-center justify-between gap-3 py-3 text-sm">
              <span className="min-w-0">
                <span className="flex items-center gap-2">
                  <span className="font-medium">{humanize(d.doc_type)}</span>
                  {d.status === "AVAILABLE" ? null : <Badge value={d.status} />}
                </span>
                <span className="block text-xs text-slate-500">
                  {d.mime_type} · {formatBytes(d.size_bytes)} · uploaded {formatDateTime(d.created_at)}
                </span>
              </span>
              <DocumentLink action={documentLink.bind(null, v.lawyer_id, d.id)} />
            </li>
          ))}
        </ul>
      )}
    </Panel>
  );
}

function StatusSection({ v }: { v: Verification }) {
  const decided = v.decided_at !== null;
  const checklist = v.checklist ?? {};
  const checked = Object.keys(checklist).length > 0;
  return (
    <Panel title="Verification status">
      <dl className="space-y-3 text-sm">
        <div className="flex items-center justify-between gap-2">
          <dt className="text-slate-500">This attempt</dt>
          <dd>
            <Badge value={v.status} />
          </dd>
        </div>
        <div className="flex items-center justify-between gap-2">
          <dt className="text-slate-500">Lawyer now</dt>
          <dd>
            <Badge value={v.lawyer.verification_status} />
          </dd>
        </div>
        <div className="flex justify-between gap-2">
          <dt className="text-slate-500">Reviewer</dt>
          <dd className="text-right">
            {v.assigned_to_name ?? (v.assigned_to ? "Staff member" : "Unassigned")}
          </dd>
        </div>
        <div className="flex justify-between gap-2">
          <dt className="text-slate-500">Review started</dt>
          <dd className="text-right">{formatDateTime(v.review_started_at)}</dd>
        </div>
        {decided ? (
          <div className="flex justify-between gap-2">
            <dt className="text-slate-500">Decided</dt>
            <dd className="text-right">
              {formatDateTime(v.decided_at)}
              {v.decided_by_name ? (
                <span className="block text-xs text-slate-500">by {v.decided_by_name}</span>
              ) : null}
            </dd>
          </div>
        ) : null}
      </dl>
      {v.decision_reason ? (
        <div className="mt-4">
          <p className="text-xs font-medium text-slate-500">Message to the lawyer</p>
          <p className="mt-1 rounded-md bg-slate-50 px-3 py-2 text-sm whitespace-pre-wrap">
            {v.decision_reason}
          </p>
        </div>
      ) : null}
      {v.internal_notes ? (
        <div className="mt-4">
          <p className="text-xs font-medium text-slate-500">Internal notes</p>
          <p className="mt-1 rounded-md bg-amber-50 px-3 py-2 text-sm whitespace-pre-wrap text-amber-950">
            {v.internal_notes}
          </p>
        </div>
      ) : null}
      {checked ? (
        <ul className="mt-4 space-y-1 text-sm">
          {CHECKLIST.map(([key, label]) => (
            <li key={key} className="flex items-start gap-2">
              <span aria-hidden="true" className={checklist[key] ? "text-emerald-600" : "text-red-600"}>
                {checklist[key] ? "✓" : "✗"}
              </span>
              <span>
                {label}
                <span className="sr-only">{checklist[key] ? " (confirmed)" : " (not confirmed)"}</span>
              </span>
            </li>
          ))}
        </ul>
      ) : null}
    </Panel>
  );
}

function SubmissionHistory({ v }: { v: Verification }) {
  return (
    <Panel title="Submission history">
      <ol className="space-y-2">
        {v.attempts.map((a) => {
          const current = a.id === v.id;
          return (
            <li key={a.id}>
              <Link
                href={`/verifications/${a.id}`}
                aria-current={current ? "page" : undefined}
                className={`block rounded-lg border px-3 py-2 text-sm ${current ? "border-brand-600 bg-brand-50" : "border-slate-200 hover:border-slate-400"}`}
              >
                <span className="flex items-center justify-between gap-2">
                  <span className="font-medium">Attempt {a.attempt_no}</span>
                  <Badge value={a.status} />
                </span>
                <span className="mt-0.5 block text-xs text-slate-500">
                  Submitted {formatDateTime(a.submitted_at)}
                  {a.decided_at ? ` · decided ${formatDateTime(a.decided_at)}` : ""}
                  {a.decided_by_name ? ` by ${a.decided_by_name}` : ""}
                </span>
                {a.decision_reason ? (
                  <span className="mt-1 line-clamp-2 block text-xs text-slate-600">{a.decision_reason}</span>
                ) : null}
              </Link>
            </li>
          );
        })}
      </ol>
    </Panel>
  );
}

/**
 * Reviewing a lawyer's verification: the application as submitted, the
 * documents, the decision, and every status change. All decisions are
 * authorized, audited and recorded by the API.
 */
export default async function VerificationPage({ params }: { params: Promise<{ verificationId: string }> }) {
  const session = await requirePermission("lawyer.verify");
  const { verificationId } = await params;
  if (!isUuid(verificationId)) notFound();
  const res = await adminGet(`/api/v1/admin/verifications/${verificationId}`, verificationSchema);
  if (!res.ok && res.status === 404) notFound();
  if (!res.ok) return <ErrorState failure={res} retryHref={`/verifications/${verificationId}`} />;
  const v = res.data;
  const p = v.application.profile;
  const acts = reviewActions({
    attemptStatus: v.status,
    profileStatus: v.lawyer.verification_status,
    assignedToMe: v.assigned_to === session.userId,
    unassigned: v.assigned_to === null,
    superAdmin: session.roles.includes("SUPER_ADMIN"),
    canVerify: true,
    canManage: hasPermission(session, "lawyer.manage"),
  });
  const latest = v.attempts[0];
  const noActions = !acts.startReview && !acts.decide && !acts.suspend && !acts.reinstate;

  return (
    <>
      <PageHeader
        title={v.lawyer.display_name}
        description={`Verification · attempt ${v.attempt_no} of ${v.attempts.length}`}
        actions={
          <span className="flex gap-4 text-sm">
            {hasPermission(session, "lawyer.read") ? (
              <Link href={`/lawyers/${v.lawyer_id}`} className="underline">
                Lawyer profile
              </Link>
            ) : null}
            <Link href="/verifications" className="underline">
              Back to the queue
            </Link>
          </span>
        }
      />

      {latest && latest.id !== v.id ? (
        <p className="mb-6 rounded-lg border border-sky-200 bg-sky-50 px-4 py-3 text-sm text-sky-900">
          This is an earlier attempt.{" "}
          <Link href={`/verifications/${latest.id}`} className="font-medium underline">
            Open attempt {latest.attempt_no}
          </Link>{" "}
          ({humanize(latest.status)}).
        </p>
      ) : null}

      <div className="grid gap-6 lg:grid-cols-3">
        <div className="min-w-0 space-y-6 lg:col-span-2">
          <PersonalSection v={v} p={p} />
          {p ? (
            <>
              <ProfessionalSection p={p} />
              <EnrolmentSection p={p} now={new Date(v.submitted_at)} />
              <PracticeAreasSection p={p} />
            </>
          ) : (
            <Panel title="Application">
              <p className="text-sm text-slate-500">
                The submitted profile is not available for this attempt.
              </p>
            </Panel>
          )}
          <DocumentsSection v={v} />
          <ApplicationSection v={v} />
        </div>

        <aside className="min-w-0 space-y-6">
          <StatusSection v={v} />

          <Panel title="Actions">
            <div className="space-y-4">
              {acts.startReview ? (
                <ConfirmAction
                  label="Start review"
                  title="Start this review?"
                  description="It will be assigned to you, and only you (or a super admin) can decide it."
                  confirmLabel="Start review"
                  action={startReview.bind(null, v.id)}
                />
              ) : null}
              {acts.decide ? (
                <div className="flex flex-wrap gap-2">
                  <ConfirmAction
                    label="Approve"
                    title={`Approve ${v.lawyer.display_name}?`}
                    description="Confirm every check. The lawyer becomes visible and can take bookings."
                    confirmLabel="Approve"
                    action={approve.bind(null, v.id)}
                  >
                    <fieldset className="space-y-2 text-sm">
                      <legend className="sr-only">Checklist</legend>
                      {CHECKLIST.map(([name, label]) => (
                        <label key={name} className="flex items-start gap-2">
                          <input type="checkbox" name={name} required className="mt-0.5" />
                          {label}
                        </label>
                      ))}
                    </fieldset>
                    {notes}
                  </ConfirmAction>
                  <ConfirmAction
                    label="Request more information"
                    title="Ask for more information?"
                    description="The lawyer sees your message, can update the application and resubmit."
                    confirmLabel="Send request"
                    reason={{ label: "Message to the lawyer", minLength: 10 }}
                    action={requestInformation.bind(null, v.id)}
                  >
                    {notes}
                  </ConfirmAction>
                  <ConfirmAction
                    label="Reject"
                    title="Reject this application?"
                    description="The lawyer sees the reason and may correct the application and resubmit."
                    confirmLabel="Reject"
                    tone="danger"
                    reason={{ label: "Reason shown to the lawyer", minLength: 10 }}
                    action={reject.bind(null, v.id)}
                  >
                    {notes}
                  </ConfirmAction>
                </div>
              ) : null}
              {acts.decidedElsewhere ? (
                <p className="text-sm text-slate-500">
                  {v.assigned_to_name ?? "Another reviewer"} is deciding this application.
                </p>
              ) : null}
              <LawyerStatusActions
                lawyer={v.lawyer}
                suspend={acts.suspend}
                closesReview={acts.suspendClosesReview}
                reinstate={acts.reinstate}
              />
              {noActions && !acts.decidedElsewhere ? (
                <p className="text-sm text-slate-500">No action is available to you on this application.</p>
              ) : null}
            </div>
          </Panel>

          <SubmissionHistory v={v} />

          <Panel title="Status history" description="Every change, with who made it, when and why.">
            <StatusTimeline events={v.history} />
          </Panel>
        </aside>
      </div>
    </>
  );
}
