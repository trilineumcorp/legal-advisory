import { humanize } from "@/lib/console/format";

type Tone = "green" | "amber" | "red" | "blue" | "slate";

const tones: Record<Tone, string> = {
  green: "bg-emerald-50 text-emerald-800 ring-emerald-200",
  amber: "bg-amber-50 text-amber-800 ring-amber-200",
  red: "bg-red-50 text-red-800 ring-red-200",
  blue: "bg-sky-50 text-sky-800 ring-sky-200",
  slate: "bg-slate-100 text-slate-700 ring-slate-200",
};

const byStatus: Record<string, Tone> = {
  ACTIVE: "green",
  APPROVED: "green",
  COMPLETED: "green",
  CAPTURED: "green",
  PROCESSED: "green",
  AVAILABLE: "green",
  SENT: "green",
  DELIVERED: "green",
  RESOLVED: "green",
  VISIBLE: "green",
  SUCCESS: "green",
  ACCEPTED: "blue",
  CONFIRMED: "blue",
  IN_PROGRESS: "blue",
  PROCESSING: "blue",
  INITIATED: "blue",
  OPEN: "blue",
  INVITED: "blue",
  PENDING: "amber",
  PAYMENT_PENDING: "amber",
  SUBMITTED: "amber",
  UNDER_REVIEW: "amber",
  WAITING_FOR_USER: "amber",
  MORE_INFORMATION_REQUIRED: "amber",
  RESCHEDULE_REQUESTED: "amber",
  REFUND_PENDING: "amber",
  QUEUED: "amber",
  SCANNING: "amber",
  PENDING_CUSTOMER: "amber",
  PENDING_INTERNAL: "amber",
  REQUESTED: "amber",
  HIDDEN_PENDING_REVIEW: "amber",
  HIGH: "amber",
  SUSPENDED: "red",
  REJECTED: "red",
  FAILED: "red",
  CANCELLED: "red",
  NO_SHOW: "red",
  QUARANTINED: "red",
  DEACTIVATED: "red",
  DENIED: "red",
  FAILURE: "red",
  URGENT: "red",
  HIDDEN: "red",
};

/** A status in words, coloured by what it means. */
export function Badge({ value, tone }: { value: string | null | undefined; tone?: Tone }) {
  const t = tone ?? (value ? (byStatus[value] ?? "slate") : "slate");
  return (
    <span
      className={`inline-flex rounded-full px-2 py-0.5 text-xs font-medium whitespace-nowrap ring-1 ring-inset ${tones[t]}`}
    >
      {humanize(value)}
    </span>
  );
}
