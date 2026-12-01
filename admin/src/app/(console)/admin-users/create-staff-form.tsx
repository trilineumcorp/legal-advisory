"use client";

import { useActionState } from "react";

import { FormStatus } from "@/components/console/action-form";

import { createStaff, type CreateStaffState } from "./actions";

const input = "mt-1 block w-full rounded-md border border-slate-300 px-3 py-2 text-sm";

/** Creates a staff account and shows its temporary password once. */
export function CreateStaffForm({ roles }: { roles: string[] }) {
  const [state, run, pending] = useActionState(createStaff, {} as CreateStaffState);

  return (
    <div className="space-y-4">
      {state.ok && state.password ? (
        <div role="status" className="rounded-lg border border-amber-300 bg-amber-50 p-4 text-sm">
          <p className="font-medium">Temporary password for {state.email ?? "the new account"}</p>
          <p className="mt-2 rounded bg-white px-3 py-2 font-mono text-base select-all">{state.password}</p>
          <p className="mt-2 text-amber-900">
            Copy it now and share it privately; it is not shown again. They set up an authenticator and choose
            a new password at first sign-in.
          </p>
        </div>
      ) : null}
      <form action={run} className="grid gap-4 sm:grid-cols-2">
        <label className="block text-sm">
          <span className="font-medium">Full name</span>
          <input
            name="full_name"
            required
            minLength={2}
            maxLength={120}
            autoComplete="off"
            className={input}
          />
        </label>
        <label className="block text-sm">
          <span className="font-medium">Work email</span>
          <input name="email" type="email" required maxLength={254} autoComplete="off" className={input} />
        </label>
        <fieldset className="sm:col-span-2">
          <legend className="text-sm font-medium">Roles (one to three)</legend>
          <div className="mt-1 flex flex-wrap gap-4">
            {roles.map((r) => (
              <label key={r} className="flex items-center gap-2 text-sm">
                <input type="checkbox" name="roles" value={r} /> {r.replaceAll("_", " ").toLowerCase()}
              </label>
            ))}
          </div>
        </fieldset>
        <div className="space-y-3 sm:col-span-2">
          {state.ok ? null : <FormStatus state={state} />}
          <button
            type="submit"
            disabled={pending}
            className="rounded-md bg-brand-700 px-4 py-2 text-sm font-medium text-white hover:bg-brand-900 disabled:opacity-50"
          >
            {pending ? "Creating…" : "Create staff account"}
          </button>
        </div>
      </form>
    </div>
  );
}
