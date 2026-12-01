"use client";

import { useActionState, useEffect, useRef, useState } from "react";

import { FormStatus } from "@/components/console/action-form";
import type { ActionState } from "@/components/console/confirm-action";

const control = "mt-1 block w-full rounded-md border border-slate-300 px-3 py-2 text-sm";

/**
 * Reply to the requester or add an internal note, with up to five files and
 * an optional status change. The server action uploads the files and the
 * API records every part of it.
 */
export function ReplyForm({
  action,
  disputeOpen,
}: {
  action: (state: ActionState, form: FormData) => Promise<ActionState>;
  /** An open dispute must be decided before the ticket can be resolved. */
  disputeOpen: boolean;
}) {
  const [state, run, pending] = useActionState(action, {} as ActionState);
  const [internal, setInternal] = useState(false);
  const form = useRef<HTMLFormElement>(null);
  useEffect(() => {
    if (state.ok) form.current?.reset();
  }, [state]);

  return (
    <form ref={form} action={run} className="space-y-3">
      <div
        className="flex gap-1 rounded-lg bg-slate-100 p-1 text-sm"
        role="radiogroup"
        aria-label="Message type"
      >
        {[
          [false, "Reply to requester"],
          [true, "Internal note"],
        ].map(([value, label]) => (
          <button
            key={String(value)}
            type="button"
            role="radio"
            aria-checked={internal === value}
            onClick={() => setInternal(value as boolean)}
            className={`flex-1 rounded-md px-3 py-1.5 ${internal === value ? "bg-white font-medium shadow-sm" : "text-slate-600"}`}
          >
            {label as string}
          </button>
        ))}
      </div>
      {internal ? <input type="hidden" name="internal" value="on" /> : null}
      <label className="block text-sm">
        <span className="sr-only">Message</span>
        <textarea
          name="body"
          maxLength={10000}
          rows={5}
          placeholder={internal ? "Only staff will see this note." : "Your reply. The requester is notified."}
          className={`${control} ${internal ? "border-amber-300 bg-amber-50" : ""}`}
        />
      </label>
      <div className="flex flex-wrap items-end gap-4">
        <label className="block text-sm">
          <span className="font-medium">Files (optional)</span>
          <input
            type="file"
            name="files"
            multiple
            accept="application/pdf,image/jpeg,image/png"
            className="mt-1 block text-sm file:mr-3 file:rounded-md file:border file:border-slate-300 file:bg-white file:px-3 file:py-1.5"
          />
          <span className="text-xs text-slate-500">PDF, JPEG or PNG, up to 10 MB each, at most 5.</span>
        </label>
        {internal ? null : (
          <label className="block text-sm">
            <span className="font-medium">Then set status</span>
            <select name="status" defaultValue="" className={control}>
              <option value="">Keep (open tickets move to In progress)</option>
              <option value="IN_PROGRESS">In progress</option>
              <option value="WAITING_FOR_USER">Waiting for user</option>
              {disputeOpen ? null : <option value="RESOLVED">Resolved</option>}
            </select>
          </label>
        )}
      </div>
      <FormStatus state={state} />
      <button
        type="submit"
        disabled={pending}
        className={`rounded-md px-4 py-2 text-sm font-medium text-white disabled:opacity-50 ${
          internal ? "bg-amber-700 hover:bg-amber-800" : "bg-brand-700 hover:bg-brand-900"
        }`}
      >
        {pending ? "Sending…" : internal ? "Add note" : "Send reply"}
      </button>
    </form>
  );
}
