import Link from "next/link";

import { ConfirmAction } from "@/components/console/confirm-action";
import { humanize } from "@/lib/console/format";
import type { ReviewedLawyer } from "@/lib/console/schemas";
import { reinstateOutcome } from "@/lib/console/verification";

import { reinstateLawyer, suspendLawyer } from "./actions";

/**
 * Suspend or reinstate a lawyer, with what it will change spelled out. Shown
 * only when the page decided the viewer may; the API checks again.
 */
export function LawyerStatusActions({
  lawyer,
  suspend,
  closesReview,
  reinstate,
}: {
  lawyer: ReviewedLawyer;
  suspend: boolean;
  closesReview: boolean;
  reinstate: boolean;
}) {
  if (!suspend && !reinstate) return null;
  const n = lawyer.upcoming_bookings;
  const effects = [
    lawyer.verification_status === "APPROVED"
      ? "They disappear from search and cannot be booked, paid or rescheduled with."
      : "They cannot submit or resubmit their application.",
    closesReview
      ? "Their open review is closed as rejected; they see a neutral message, not your reason."
      : null,
    n > 0
      ? `${n} upcoming paid consultation${n === 1 ? " is" : "s are"} not cancelled automatically.`
      : "They have no upcoming paid consultations.",
  ].filter((x): x is string => x !== null);

  return (
    <div className="space-y-3">
      {suspend ? (
        <>
          <ConfirmAction
            label="Suspend"
            title={`Suspend ${lawyer.display_name}?`}
            description={effects.join(" ")}
            confirmLabel="Suspend"
            tone="danger"
            reason={{ label: "Reason (staff only)", minLength: 10 }}
            action={suspendLawyer.bind(null, lawyer.id)}
          />
          {n > 0 ? (
            <p className="text-xs text-slate-500">
              <Link href={`/bookings?lawyer_id=${lawyer.id}&sort=start`} className="underline">
                {n} upcoming consultation{n === 1 ? "" : "s"}
              </Link>{" "}
              would be kept.
            </p>
          ) : null}
        </>
      ) : null}
      {reinstate ? (
        <>
          <ConfirmAction
            label="Reinstate"
            title={`Reinstate ${lawyer.display_name}?`}
            description={reinstateOutcome(lawyer.suspended_from)}
            confirmLabel="Reinstate"
            reason={{ label: "Reason (staff only)", minLength: 10 }}
            action={reinstateLawyer.bind(null, lawyer.id)}
          />
          {lawyer.suspended_from ? (
            <p className="text-xs text-slate-500">Returns to: {humanize(lawyer.suspended_from)}</p>
          ) : null}
        </>
      ) : null}
    </div>
  );
}
