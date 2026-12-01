"use client";

import { useActionState } from "react";

import { login, type LoginState } from "./actions";

const input =
  "mt-1 block w-full rounded-md border border-slate-300 px-3 py-2 focus:border-brand-600 focus:ring-2 focus:ring-brand-100 focus:outline-none";
const button =
  "w-full rounded-md bg-brand-700 px-4 py-2 text-sm font-medium text-white hover:bg-brand-900 disabled:opacity-50";

function Error({ message }: { message?: string }) {
  return message ? (
    <p role="alert" className="rounded-md bg-red-50 px-3 py-2 text-sm text-red-800">
      {message}
    </p>
  ) : null;
}

/** The secret in groups of four, easier to type. */
function grouped(secret: string): string {
  return secret.match(/.{1,4}/g)?.join(" ") ?? secret;
}

export function LoginForm({ next, notice }: { next: string; notice?: string }) {
  const [state, action, pending] = useActionState(login, { step: "password" } as LoginState);

  if (state.step === "password") {
    return (
      <form action={action} className="mt-6 space-y-4">
        {notice ? (
          <p className="rounded-md bg-emerald-50 px-3 py-2 text-sm text-emerald-800">{notice}</p>
        ) : null}
        <Error message={state.error} />
        <label className="block text-sm">
          <span className="font-medium">Work email</span>
          <input
            name="email"
            type="email"
            required
            autoComplete="username"
            defaultValue={state.email}
            className={input}
          />
        </label>
        <label className="block text-sm">
          <span className="font-medium">Password</span>
          <input name="password" type="password" required autoComplete="current-password" className={input} />
        </label>
        <button type="submit" disabled={pending} className={button}>
          {pending ? "Checking…" : "Continue"}
        </button>
      </form>
    );
  }

  return (
    <form action={action} className="mt-6 space-y-4">
      <input type="hidden" name="stage" value="code" />
      <input type="hidden" name="next" value={next} />
      {state.step === "setup" ? (
        <div className="space-y-2 text-sm">
          <p className="font-medium">Set up two-factor authentication</p>
          <p className="text-slate-600">
            Add this key to an authenticator app (Google Authenticator, Microsoft Authenticator, 1Password…),
            then enter the code it shows. The key is shown only now.
          </p>
          <p className="rounded-md bg-slate-100 px-3 py-2 font-mono text-sm tracking-wider break-all select-all">
            {grouped(state.secret)}
          </p>
          <a href={state.uri} className="text-brand-700 underline">
            Open in an authenticator app on this device
          </a>
        </div>
      ) : (
        <p className="text-sm text-slate-600">Enter the 6-digit code from your authenticator app.</p>
      )}
      <Error message={state.error} />
      <label className="block text-sm">
        <span className="font-medium">Code</span>
        <input
          name="code"
          inputMode="numeric"
          autoComplete="one-time-code"
          pattern="[0-9 ]{6,7}"
          maxLength={7}
          required
          autoFocus
          className={`${input} tracking-widest`}
        />
      </label>
      <button type="submit" disabled={pending} className={button}>
        {pending ? "Verifying…" : "Sign in"}
      </button>
    </form>
  );
}
