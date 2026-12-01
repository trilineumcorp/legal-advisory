"use client";

import { useActionState } from "react";

import type { ActionState } from "@/components/console/confirm-action";

/**
 * Asks for a reason, then shows a short-lived link to a private verification
 * document. The link is never stored; asking again issues a new one.
 */
export function DocumentLink({
  action,
}: {
  action: (state: ActionState, form: FormData) => Promise<ActionState>;
}) {
  const [state, run, pending] = useActionState(action, {} as ActionState);
  if (state.ok && state.message) {
    return (
      <a
        href={state.message}
        target="_blank"
        rel="noopener noreferrer"
        className="text-sm font-medium text-brand-700 underline"
      >
        Open document (link expires shortly)
      </a>
    );
  }
  return (
    <form action={run} className="flex flex-wrap items-center gap-2">
      <input
        name="reason"
        required
        minLength={10}
        maxLength={500}
        placeholder="Reason for opening (audited)"
        className="min-w-56 flex-1 rounded-md border border-slate-300 px-2 py-1 text-sm"
      />
      <button
        type="submit"
        disabled={pending}
        className="rounded-md border border-slate-300 px-2 py-1 text-xs hover:bg-slate-100"
      >
        {pending ? "…" : "Get link"}
      </button>
      {state.error ? <span className="text-xs text-red-700">{state.error}</span> : null}
    </form>
  );
}
