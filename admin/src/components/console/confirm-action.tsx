"use client";

import { useActionState, useEffect, useId, useRef, type ReactNode } from "react";

export type ActionState = { ok?: boolean; error?: string; fields?: Record<string, string>; message?: string };

const tones = {
  danger: "bg-red-700 hover:bg-red-800",
  primary: "bg-brand-700 hover:bg-brand-900",
};

/**
 * A button that asks for confirmation (and, when given, a reason) in a modal
 * dialog before running a server action. The action checks permission and
 * the API decides; this only makes sure nobody does it by accident.
 */
export function ConfirmAction({
  label,
  title,
  description,
  confirmLabel,
  action,
  tone = "primary",
  reason,
  children,
  small,
}: {
  label: string;
  title: string;
  description: string;
  confirmLabel: string;
  action: (state: ActionState, form: FormData) => Promise<ActionState>;
  tone?: keyof typeof tones;
  reason?: { label: string; minLength: number };
  /** Extra inputs inside the form. */
  children?: ReactNode;
  small?: boolean;
}) {
  const dialog = useRef<HTMLDialogElement>(null);
  const titleId = useId();
  const [state, run, pending] = useActionState(action, {} as ActionState);

  useEffect(() => {
    if (state.ok) dialog.current?.close();
  }, [state]);

  return (
    <>
      <button
        type="button"
        onClick={() => dialog.current?.showModal()}
        className={`rounded-md border border-slate-300 bg-white font-medium hover:bg-slate-100 ${small ? "px-2 py-1 text-xs" : "px-3 py-1.5 text-sm"}`}
      >
        {label}
      </button>
      {state.ok && state.message ? (
        <p role="status" className="mt-1 text-xs text-emerald-700">
          {state.message}
        </p>
      ) : null}
      <dialog
        ref={dialog}
        aria-labelledby={titleId}
        className="m-auto w-full max-w-md rounded-xl p-0 shadow-xl backdrop:bg-slate-900/40"
      >
        <form action={run} className="space-y-4 p-6">
          <h2 id={titleId} className="text-lg font-semibold">
            {title}
          </h2>
          <p className="text-sm text-slate-600">{description}</p>
          {children}
          {reason ? (
            <label className="block text-sm">
              <span className="font-medium">{reason.label}</span>
              <textarea
                name="reason"
                required
                minLength={reason.minLength}
                maxLength={1000}
                rows={3}
                className="mt-1 block w-full rounded-md border border-slate-300 px-3 py-2"
              />
              <span className="text-xs text-slate-500">
                At least {reason.minLength} characters. Kept in the audit log.
              </span>
            </label>
          ) : null}
          {state.error ? (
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
          ) : null}
          <div className="flex justify-end gap-2">
            <button
              type="button"
              onClick={() => dialog.current?.close()}
              className="rounded-md border border-slate-300 px-4 py-2 text-sm hover:bg-slate-100"
            >
              Cancel
            </button>
            <button
              type="submit"
              disabled={pending}
              className={`rounded-md px-4 py-2 text-sm font-medium text-white disabled:opacity-50 ${tones[tone]}`}
            >
              {pending ? "Working…" : confirmLabel}
            </button>
          </div>
        </form>
      </dialog>
    </>
  );
}
