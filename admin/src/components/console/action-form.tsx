"use client";

import { useActionState, type ReactNode } from "react";

import type { ActionState } from "./confirm-action";

/**
 * An inline form for a server action that needs no confirmation (a reply, a
 * filter-like change). Shows the API's error, field messages and success
 * message. The action checks permission and the API decides.
 */
export function ActionForm({
  action,
  submitLabel,
  children,
  className = "space-y-3",
}: {
  action: (state: ActionState, form: FormData) => Promise<ActionState>;
  submitLabel: string;
  children: ReactNode;
  className?: string;
}) {
  const [state, run, pending] = useActionState(action, {} as ActionState);
  return (
    <form action={run} className={className}>
      {children}
      <FormStatus state={state} />
      <button
        type="submit"
        disabled={pending}
        className="rounded-md bg-brand-700 px-4 py-2 text-sm font-medium text-white hover:bg-brand-900 disabled:opacity-50"
      >
        {pending ? "Working…" : submitLabel}
      </button>
    </form>
  );
}

/** The outcome of the last submission. */
export function FormStatus({ state }: { state: ActionState }) {
  if (state.error) {
    return (
      <p role="alert" className="rounded-md bg-red-50 px-3 py-2 text-sm text-red-800">
        {state.error}
        {state.fields
          ? Object.entries(state.fields).map(([f, m]) => (
              <span key={f} className="block text-xs">
                {f.replaceAll("_", " ")} {m}
              </span>
            ))
          : null}
      </p>
    );
  }
  if (state.ok && state.message) {
    return (
      <p role="status" className="text-sm text-emerald-700">
        {state.message}
      </p>
    );
  }
  return null;
}
