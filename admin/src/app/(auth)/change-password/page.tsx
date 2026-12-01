import type { Metadata } from "next";

import { requireSession } from "@/lib/auth/dal";

import { ChangePasswordForm } from "./change-password-form";

export const metadata: Metadata = { title: "Change password" };

/** Required after signing in with a temporary password; available to every staff member. */
export default async function ChangePasswordPage() {
  const session = await requireSession();
  return (
    <main className="flex min-h-screen items-center justify-center px-4">
      <div className="w-full max-w-sm rounded-xl border border-slate-200 bg-white p-8 shadow-sm">
        <p className="text-xs font-semibold tracking-wider text-brand-600 uppercase">Legal Advisory</p>
        <h1 className="mt-1 text-xl font-semibold">Choose a new password</h1>
        <p className="mt-2 text-sm text-slate-600">
          {session.passwordChangeRequired
            ? "You signed in with a temporary password. Choose your own before continuing."
            : "You will be signed out everywhere and asked to sign in again."}
        </p>
        <ChangePasswordForm />
      </div>
    </main>
  );
}
