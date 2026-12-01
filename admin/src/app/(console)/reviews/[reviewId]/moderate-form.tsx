"use client";

import { useRouter } from "next/navigation";
import { useState } from "react";

import { errorMessage } from "@/lib/api/error-message";
import { reasonError } from "@/lib/reviews/reason";

const LABELS = { HIDE: "Hide review", RESTORE: "Keep it visible" } as const;

/** Records a moderation decision through the BFF. The API checks permission. */
export function ModerateForm({ reviewId, actions }: { reviewId: string; actions: ("HIDE" | "RESTORE")[] }) {
  const router = useRouter();
  const [reason, setReason] = useState("");
  const [error, setError] = useState<string | null>(null);
  const [busy, setBusy] = useState(false);

  async function decide(action: "HIDE" | "RESTORE") {
    const invalid = reasonError(reason);
    if (invalid) {
      setError(invalid);
      return;
    }
    setBusy(true);
    setError(null);
    try {
      const res = await fetch(`/api/bff/reviews/${reviewId}/moderate`, {
        method: "POST",
        headers: { "Content-Type": "application/json" },
        body: JSON.stringify({ action, reason: reason.trim() }),
      });
      if (!res.ok) {
        const body: unknown = await res.json().catch(() => null);
        setError(errorMessage(body) ?? "The decision could not be saved. Try again.");
        return;
      }
      setReason("");
      router.refresh();
    } catch {
      setError("The decision could not be saved. Try again.");
    } finally {
      setBusy(false);
    }
  }

  return (
    <section className="rounded-xl border border-slate-200 bg-white p-5">
      <h2 className="mb-3 text-sm font-semibold">Decision</h2>
      <label htmlFor="moderation-reason" className="mb-1 block text-xs text-slate-500">
        Reason (kept in the audit log)
      </label>
      <textarea
        id="moderation-reason"
        value={reason}
        onChange={(e) => setReason(e.target.value)}
        maxLength={1000}
        rows={3}
        disabled={busy}
        className="w-full rounded-lg border border-slate-300 p-2 text-sm"
      />
      {error ? (
        <p role="alert" className="mt-2 text-sm text-red-700">
          {error}
        </p>
      ) : null}
      <div className="mt-3 flex flex-wrap gap-2">
        {actions.map((action) => (
          <button
            key={action}
            type="button"
            disabled={busy}
            onClick={() => void decide(action)}
            className="rounded-lg border border-slate-900 px-3 py-1.5 text-sm font-medium disabled:opacity-50"
          >
            {LABELS[action]}
          </button>
        ))}
      </div>
    </section>
  );
}
