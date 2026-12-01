import { formatDateTime } from "@/lib/console/format";
import type { StatusEvent } from "@/lib/console/schemas";
import { eventLabel } from "@/lib/console/verification";

import { Badge } from "./badge";

const dots: Record<string, string> = {
  SUBMITTED: "bg-sky-500",
  REVIEW_STARTED: "bg-sky-500",
  APPROVED: "bg-emerald-500",
  REINSTATED: "bg-emerald-500",
  MORE_INFORMATION_REQUESTED: "bg-amber-500",
  REJECTED: "bg-red-500",
  SUSPENDED: "bg-red-600",
};

function actor(e: StatusEvent): string {
  const who = e.actor_name ?? (e.actor_type === "LAWYER" ? "The lawyer" : "A staff member");
  return e.actor_type === "LAWYER" ? `${who} (lawyer)` : `${who} (staff)`;
}

/**
 * A lawyer's verification status history, newest first: what happened, the
 * status before and after, who did it, when, and why.
 */
export function StatusTimeline({ events }: { events: StatusEvent[] }) {
  if (events.length === 0) {
    return <p className="text-sm text-slate-500">No status changes yet.</p>;
  }
  return (
    <ol className="relative ml-1.5 space-y-6 border-l border-slate-200">
      {events.map((e) => (
        <li key={e.id} className="relative pl-6">
          <span
            aria-hidden="true"
            className={`absolute top-1 -left-[5px] h-2.5 w-2.5 rounded-full ring-4 ring-white ${dots[e.action] ?? "bg-slate-400"}`}
          />
          <p className="text-sm font-medium text-slate-900">{eventLabel(e.action)}</p>
          <p className="mt-1 flex flex-wrap items-center gap-1.5">
            {e.from_status ? (
              <>
                <Badge value={e.from_status} />
                <span className="text-xs text-slate-400" aria-label="changed to">
                  →
                </span>
              </>
            ) : null}
            <Badge value={e.to_status} />
          </p>
          <p className="mt-1.5 text-xs text-slate-500">
            {actor(e)} · <time dateTime={e.occurred_at}>{formatDateTime(e.occurred_at)}</time>
          </p>
          {e.reason ? (
            <blockquote className="mt-2 rounded-md border-l-2 border-slate-300 bg-slate-50 px-3 py-2 text-sm whitespace-pre-wrap text-slate-700">
              {e.reason}
            </blockquote>
          ) : null}
          {e.backfilled ? (
            <p className="mt-1 text-xs text-slate-400">
              Reconstructed from records made before this history existed.
            </p>
          ) : null}
        </li>
      ))}
    </ol>
  );
}
