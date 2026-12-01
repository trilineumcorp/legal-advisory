"use client";

import { useActionState } from "react";

import { changePassword, type ChangeState } from "./actions";

const input =
  "mt-1 block w-full rounded-md border border-slate-300 px-3 py-2 focus:border-brand-600 focus:ring-2 focus:ring-brand-100 focus:outline-none";

export function ChangePasswordForm() {
  const [state, action, pending] = useActionState(changePassword, {} as ChangeState);
  const field = (name: string, label: string, autoComplete: string) => (
    <label className="block text-sm">
      <span className="font-medium">{label}</span>
      <input name={name} type="password" required autoComplete={autoComplete} className={input} />
      {state.fields?.[name] ? (
        <span className="mt-1 block text-xs text-red-700">
          {label} {state.fields[name]}.
        </span>
      ) : null}
    </label>
  );
  return (
    <form action={action} className="mt-6 space-y-4">
      {state.error ? (
        <p role="alert" className="rounded-md bg-red-50 px-3 py-2 text-sm text-red-800">
          {state.error}
        </p>
      ) : null}
      {field("current_password", "Current password", "current-password")}
      {field("new_password", "New password", "new-password")}
      {field("confirm_password", "Repeat the new password", "new-password")}
      <p className="text-xs text-slate-500">At least 10 characters; avoid your name or email.</p>
      <button
        type="submit"
        disabled={pending}
        className="w-full rounded-md bg-brand-700 px-4 py-2 text-sm font-medium text-white hover:bg-brand-900 disabled:opacity-50"
      >
        {pending ? "Saving…" : "Change password"}
      </button>
    </form>
  );
}
