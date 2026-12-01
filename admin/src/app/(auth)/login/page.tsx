import type { Metadata } from "next";
import { redirect } from "next/navigation";

import { getSession } from "@/lib/auth/session";
import { safeRedirectPath } from "@/lib/security/redirect";

import { LoginForm } from "./login-form";

export const metadata: Metadata = { title: "Sign in" };

/**
 * Staff sign-in: work email and password, then a code from an authenticator
 * app. Client and lawyer accounts cannot sign in here.
 */
export default async function LoginPage({
  searchParams,
}: {
  searchParams: Promise<Record<string, string | string[] | undefined>>;
}) {
  const query = await searchParams;
  const next = safeRedirectPath(typeof query.next === "string" ? query.next : undefined);
  if (await getSession()) redirect(next);
  const notice = query.changed === "1" ? "Your password was changed. Sign in with the new one." : undefined;
  return (
    <main className="flex min-h-screen items-center justify-center px-4">
      <div className="w-full max-w-sm rounded-xl border border-slate-200 bg-white p-8 shadow-sm">
        <p className="text-xs font-semibold tracking-wider text-brand-600 uppercase">Legal Advisory</p>
        <h1 className="mt-1 text-xl font-semibold">Admin console</h1>
        <LoginForm next={next} notice={notice} />
      </div>
    </main>
  );
}
