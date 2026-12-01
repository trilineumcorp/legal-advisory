import type { Metadata } from "next";
import Link from "next/link";
import { notFound } from "next/navigation";
import type { ReactNode } from "react";

import { ActionForm } from "@/components/console/action-form";
import { Badge } from "@/components/console/badge";
import { ConfirmAction } from "@/components/console/confirm-action";
import { ErrorState } from "@/components/console/error-state";
import { Panel } from "@/components/console/facts";
import { PageHeader } from "@/components/layout/page-header";
import { adminGet } from "@/lib/api/admin";
import { requirePermission } from "@/lib/auth/dal";
import { hasPermission } from "@/lib/auth/permissions";
import { isUuid } from "@/lib/console/action";
import { formatBytes, formatDateTime, formatMoney, humanize } from "@/lib/console/format";
import {
  agentsSchema,
  ticketDetailSchema,
  type StaffDispute,
  type Ticket,
  type TicketEvent,
  type TicketMessage,
} from "@/lib/console/schemas";
import {
  describeEvent,
  disputeReason,
  outcomeLabel,
  TICKET_PRIORITIES,
  TICKET_STATUSES,
} from "@/lib/console/support";

import {
  assignTicket,
  attachmentLink,
  replyToTicket,
  resolveDispute,
  setTicketPriority,
  setTicketStatus,
  startDisputeReview,
} from "../actions";
import { AttachmentLink } from "../attachment-link";
import { ReplyForm } from "../reply-form";

export const metadata: Metadata = { title: "Support ticket" };

const select = "mt-1 block w-full rounded-md border border-slate-300 bg-white px-3 py-2 text-sm";

/** Whether the first response is late (judged when the page is rendered). */
function responseOverdue(t: Ticket): boolean {
  return !t.first_response_at && t.sla_due_at !== null && Date.parse(t.sla_due_at) < Date.now();
}

function Row({ label, children }: { label: string; children: ReactNode }) {
  return (
    <div className="flex justify-between gap-3 py-1.5 text-sm">
      <dt className="text-slate-500">{label}</dt>
      <dd className="text-right">{children}</dd>
    </div>
  );
}

function Message({ m, ticketId }: { m: TicketMessage; ticketId: string }) {
  const tone = m.internal
    ? "border-amber-200 bg-amber-50"
    : m.author_type === "REQUESTER"
      ? "border-slate-200 bg-white"
      : "border-brand-100 bg-brand-50";
  return (
    <li className={`rounded-lg border p-4 text-sm ${tone}`}>
      <p className="mb-2 flex flex-wrap items-center gap-x-2 text-xs text-slate-500">
        <span className="font-medium text-slate-800">{m.author_name || humanize(m.author_type)}</span>
        <span>
          {m.author_type === "REQUESTER" ? "Requester" : m.author_type === "SYSTEM" ? "System" : "Staff"}
        </span>
        <span>· {formatDateTime(m.created_at)}</span>
        {m.internal ? <Badge value="INTERNAL_NOTE" tone="amber" /> : null}
      </p>
      {m.body ? <p className="whitespace-pre-wrap text-slate-800">{m.body}</p> : null}
      {m.attachments.length > 0 ? (
        <div className="mt-3 flex flex-wrap gap-2">
          {m.attachments.map((a) => (
            <AttachmentLink
              key={a.id}
              filename={a.filename}
              detail={a.status === "AVAILABLE" ? formatBytes(a.size_bytes) : humanize(a.status)}
              getLink={attachmentLink.bind(null, ticketId, a.id)}
            />
          ))}
        </div>
      ) : null}
    </li>
  );
}

function Timeline({ events }: { events: TicketEvent[] }) {
  return (
    <ol className="relative ml-1.5 space-y-4 border-l border-slate-200">
      {events.map((e) => (
        <li key={e.id} className="relative pl-5 text-sm">
          <span
            aria-hidden="true"
            className={`absolute top-1.5 -left-[5px] h-2.5 w-2.5 rounded-full ring-4 ring-white ${
              e.action.startsWith("DISPUTE") ? "bg-red-500" : e.internal ? "bg-amber-500" : "bg-slate-400"
            }`}
          />
          <p className="text-slate-800">{describeEvent(e)}</p>
          <p className="text-xs text-slate-500">
            {formatDateTime(e.created_at)}
            {e.internal ? " · staff only" : ""}
          </p>
        </li>
      ))}
    </ol>
  );
}

function DisputePanel({
  d,
  canManage,
  canDecide,
}: {
  d: StaffDispute;
  canManage: boolean;
  canDecide: boolean;
}) {
  const open = d.status === "OPEN" || d.status === "UNDER_REVIEW";
  return (
    <section className="rounded-xl border border-red-200 bg-white">
      <div className="flex flex-wrap items-center justify-between gap-3 border-b border-red-100 bg-red-50 px-5 py-3">
        <h2 className="text-sm font-semibold text-red-900">Booking dispute</h2>
        <span className="flex items-center gap-2">
          <Badge value={d.status} />
          {d.earnings_held ? <Badge value="EARNINGS_HELD" tone="amber" /> : null}
        </span>
      </div>
      <div className="grid gap-6 p-5 md:grid-cols-2">
        <div className="space-y-3 text-sm">
          <h3 className="text-xs font-medium text-slate-500 uppercase">The client&apos;s claim</h3>
          <p>
            <span className="font-medium">{disputeReason(d.reason)}</span>
            <span className="text-slate-500">
              {" "}
              · asks for {outcomeLabel(d.requested_outcome).toLowerCase()}
            </span>
          </p>
          <p className="rounded-md bg-slate-50 p-3 whitespace-pre-wrap">{d.description}</p>
          <h3 className="pt-2 text-xs font-medium text-slate-500 uppercase">The lawyer&apos;s response</h3>
          {d.lawyer_response ? (
            <>
              <p className="rounded-md bg-slate-50 p-3 whitespace-pre-wrap">{d.lawyer_response}</p>
              <p className="text-xs text-slate-500">
                Sent {formatDateTime(d.lawyer_responded_at)}. The client does not see it.
              </p>
            </>
          ) : (
            <p className="text-slate-500">{open ? "Not yet. The lawyer has been notified." : "None."}</p>
          )}
        </div>
        <div>
          <h3 className="text-xs font-medium text-slate-500 uppercase">Booking</h3>
          <dl className="mt-1 divide-y divide-slate-100">
            <Row label="Reference">
              <Link href={`/bookings/${d.booking_id}`} className="font-mono text-brand-700 underline">
                {d.booking_reference}
              </Link>
            </Row>
            <Row label="Service">{d.service_title}</Row>
            <Row label="Was due">{formatDateTime(d.start_at)}</Row>
            <Row label="Status">
              <Badge value={d.booking_status} />
            </Row>
            <Row label="Paid">{formatMoney(d.total)}</Row>
            <Row label="Client">
              <Link href={`/users/${d.client_id}`} className="text-brand-700 underline">
                {d.client_name}
              </Link>
            </Row>
            <Row label="Lawyer">
              <Link href={`/lawyers/${d.lawyer_id}`} className="text-brand-700 underline">
                {d.lawyer_name}
              </Link>
            </Row>
          </dl>
        </div>
      </div>
      {d.status === "RESOLVED" ? (
        <div className="border-t border-slate-100 px-5 py-4 text-sm">
          <p className="font-medium">
            Decision: {outcomeLabel(d.outcome)}
            {d.refund_amount > 0 ? ` of ${formatMoney(d.refund_amount)}` : ""}
          </p>
          <p className="mt-1 whitespace-pre-wrap text-slate-700">{d.resolution}</p>
          <p className="mt-1 text-xs text-slate-500">
            By {d.decided_by_name ?? "staff"} on {formatDateTime(d.decided_at)}. Shown to the client and the
            lawyer.
          </p>
        </div>
      ) : null}
      {open && canManage ? (
        <div className="flex flex-wrap gap-2 border-t border-slate-100 px-5 py-4">
          {d.status === "OPEN" ? (
            <ConfirmAction
              label="Start review"
              title="Start reviewing this dispute?"
              description="The dispute moves to under review; the ticket is assigned to you if nobody has it."
              confirmLabel="Start review"
              action={startDisputeReview.bind(null, d.id)}
            />
          ) : null}
          {canDecide ? (
            <ConfirmAction
              label="Decide"
              title="Decide this dispute"
              description={`The client paid ${formatMoney(d.total)}. A refund is paid back to their payment method and taken from the lawyer's earnings and the platform fee in proportion. Your resolution is shown to both parties and cannot be changed.`}
              confirmLabel="Record decision"
              tone="danger"
              action={resolveDispute.bind(null, d.id)}
            >
              <fieldset className="space-y-2 text-sm">
                <legend className="font-medium">Outcome</legend>
                {[
                  ["REFUND_FULL", `Full refund (${formatMoney(d.total)})`],
                  ["REFUND_PARTIAL", "Partial refund"],
                  ["NO_REFUND", "No refund"],
                ].map(([value, label]) => (
                  <label key={value} className="flex items-center gap-2">
                    <input type="radio" name="outcome" value={value} required /> {label}
                  </label>
                ))}
              </fieldset>
              <label className="block text-sm">
                <span className="font-medium">Partial refund amount (₹)</span>
                <input name="amount" inputMode="decimal" placeholder="e.g. 750" className={select} />
                <span className="text-xs text-slate-500">
                  Only for a partial refund; less than {formatMoney(d.total)}.
                </span>
              </label>
              <label className="block text-sm">
                <span className="font-medium">Resolution (shown to the client and the lawyer)</span>
                <textarea
                  name="resolution"
                  required
                  minLength={10}
                  maxLength={2000}
                  rows={4}
                  className={select}
                />
              </label>
            </ConfirmAction>
          ) : (
            <p className="self-center text-xs text-slate-500">
              Deciding needs the booking.manage permission.
            </p>
          )}
        </div>
      ) : null}
    </section>
  );
}

function Manage({
  t,
  agents,
  disputeOpen,
}: {
  t: Ticket;
  agents: { id: string; full_name: string }[];
  disputeOpen: boolean;
}) {
  return (
    <Panel title="Manage">
      <div className="space-y-4">
        <ActionForm action={assignTicket.bind(null, t.id)} submitLabel="Save assignee" className="space-y-2">
          <label className="block text-sm">
            <span className="font-medium">Assignee</span>
            <select name="assignee_id" defaultValue={t.assigned_to ?? ""} className={select}>
              <option value="">Unassigned</option>
              {agents.map((a) => (
                <option key={a.id} value={a.id}>
                  {a.full_name}
                </option>
              ))}
            </select>
          </label>
        </ActionForm>
        <ActionForm
          action={setTicketPriority.bind(null, t.id)}
          submitLabel="Save priority"
          className="space-y-2"
        >
          <label className="block text-sm">
            <span className="font-medium">Priority</span>
            <select name="priority" defaultValue={t.priority} className={select}>
              {TICKET_PRIORITIES.map((p) => (
                <option key={p} value={p}>
                  {humanize(p)}
                </option>
              ))}
            </select>
          </label>
        </ActionForm>
        <ConfirmAction
          label="Change status"
          title="Change ticket status"
          description={
            disputeOpen
              ? "The dispute must be decided before the ticket can be resolved or closed."
              : "Waiting for user and Resolved notify the requester. Closed is final."
          }
          confirmLabel="Change status"
          action={setTicketStatus.bind(null, t.id)}
        >
          <label className="block text-sm">
            <span className="font-medium">New status</span>
            <select name="status" required defaultValue="" className={select}>
              <option value="" disabled>
                Choose…
              </option>
              {TICKET_STATUSES.filter(
                (s) => s !== t.status && !(disputeOpen && (s === "RESOLVED" || s === "CLOSED")),
              ).map((s) => (
                <option key={s} value={s}>
                  {humanize(s)}
                </option>
              ))}
            </select>
          </label>
        </ConfirmAction>
      </div>
    </Panel>
  );
}

/**
 * A support ticket for staff: the conversation with internal notes and
 * files, the dispute if there is one, management, and every action in the
 * timeline.
 */
export default async function TicketPage({ params }: { params: Promise<{ ticketId: string }> }) {
  const session = await requirePermission("support.read");
  const { ticketId } = await params;
  if (!isUuid(ticketId)) notFound();
  const [res, agentsRes] = await Promise.all([
    adminGet(`/api/v1/admin/support/tickets/${ticketId}`, ticketDetailSchema),
    adminGet("/api/v1/admin/support/agents", agentsSchema),
  ]);
  if (!res.ok && res.status === 404) notFound();
  if (!res.ok) return <ErrorState failure={res} retryHref={`/support/${ticketId}`} />;
  const { ticket: t, messages, events, dispute } = res.data;
  const closed = t.status === "CLOSED";
  const canManage = hasPermission(session, "support.manage") && !closed;
  const disputeOpen = dispute !== null && (dispute.status === "OPEN" || dispute.status === "UNDER_REVIEW");
  const overdue = responseOverdue(t);

  return (
    <>
      <PageHeader
        title={t.subject}
        description={`Ticket ${t.reference} · ${humanize(t.category)}`}
        actions={
          <Link href="/support" className="text-sm underline">
            Back to support
          </Link>
        }
      />
      <div className="grid gap-6 lg:grid-cols-3">
        <div className="min-w-0 space-y-6 lg:col-span-2">
          {dispute ? (
            <DisputePanel
              d={dispute}
              canManage={canManage}
              canDecide={hasPermission(session, "booking.manage")}
            />
          ) : null}
          <Panel title="Conversation" description="Internal notes (amber) are never shown to the requester.">
            <ol className="space-y-3">
              {messages.map((m) => (
                <Message key={m.id} m={m} ticketId={t.id} />
              ))}
            </ol>
          </Panel>
          {canManage ? (
            <Panel title="Respond">
              <ReplyForm action={replyToTicket.bind(null, t.id)} disputeOpen={disputeOpen} />
            </Panel>
          ) : closed ? (
            <p className="rounded-lg border border-slate-200 bg-slate-50 px-4 py-3 text-sm text-slate-600">
              This ticket is closed. The requester can open a new one.
            </p>
          ) : null}
        </div>
        <aside className="min-w-0 space-y-6">
          <Panel title="Details">
            <dl className="divide-y divide-slate-100">
              <Row label="Status">
                <Badge value={t.status} />
              </Row>
              <Row label="Priority">
                <Badge value={t.priority} />
              </Row>
              <Row label="From">
                {hasPermission(session, "user.read") ? (
                  <Link href={`/users/${t.requester_id}`} className="text-brand-700 underline">
                    {t.requester_name}
                  </Link>
                ) : (
                  t.requester_name
                )}{" "}
                <span className="text-xs text-slate-500">({humanize(t.requester_type)})</span>
              </Row>
              <Row label="Assignee">{t.assignee_name ?? "Unassigned"}</Row>
              {t.booking_id ? (
                <Row label="Booking">
                  <Link href={`/bookings/${t.booking_id}`} className="text-brand-700 underline">
                    Open booking
                  </Link>
                </Row>
              ) : null}
              <Row label="Opened">{formatDateTime(t.created_at)}</Row>
              <Row label="First response">
                {t.first_response_at ? (
                  formatDateTime(t.first_response_at)
                ) : (
                  <span className={overdue ? "font-medium text-red-700" : undefined}>
                    Due {formatDateTime(t.sla_due_at)}
                  </span>
                )}
              </Row>
              <Row label="Last activity">{formatDateTime(t.last_activity_at)}</Row>
            </dl>
          </Panel>
          {canManage ? (
            <Manage t={t} agents={agentsRes.ok ? agentsRes.data.items : []} disputeOpen={disputeOpen} />
          ) : null}
          <Panel title="Timeline" description="Every action, with who did it. It cannot be edited.">
            <Timeline events={events} />
          </Panel>
        </aside>
      </div>
    </>
  );
}
