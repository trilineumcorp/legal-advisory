"use server";

import { cookies } from "next/headers";
import { redirect } from "next/navigation";
import { z } from "zod";

import { backendFetch } from "@/lib/api/backend";
import { parseError, parseSuccess } from "@/lib/api/envelope";
import { storeSession, tokenPairSchema } from "@/lib/auth/tokens";
import { field, rawField } from "@/lib/console/action";
import { serverEnv } from "@/lib/env";
import { safeRedirectPath } from "@/lib/security/redirect";

/**
 * Staff sign-in: email and password, then a code from an authenticator app
 * (enrolled at the first sign-in). The challenge between the two steps lives
 * in an httpOnly cookie for five minutes; the browser never sees it.
 */

export type LoginState =
  | { step: "password"; error?: string; email?: string }
  | { step: "setup"; secret: string; uri: string; error?: string }
  | { step: "verify"; error?: string };

const CHALLENGE_COOKIE = "la_admin_mfa";

async function post(path: string, body: unknown): Promise<Response | null> {
  try {
    return await backendFetch(path, {
      method: "POST",
      body: JSON.stringify(body),
      headers: { "Content-Type": "application/json" },
    });
  } catch {
    return null;
  }
}

async function message(res: Response | null): Promise<string> {
  if (!res) return "The service is unavailable. Try again shortly.";
  if (res.status === 429) return "Too many attempts. Wait a few minutes and try again.";
  return parseError(await res.json().catch(() => null))?.message ?? "Something went wrong. Try again.";
}

async function setChallenge(challenge: string) {
  (await cookies()).set(CHALLENGE_COOKIE, challenge, {
    httpOnly: true,
    secure: serverEnv().secureCookies,
    sameSite: "strict",
    path: "/login",
    maxAge: 300,
  });
}

const challengeSchema = z.object({ challenge: z.string().min(1), mfa: z.enum(["SETUP", "VERIFY"]) });
const enrolmentSchema = z.object({
  secret: z.string().min(1),
  otpauth_uri: z.string().startsWith("otpauth://"),
});

async function signIn(form: FormData): Promise<LoginState> {
  const email = field(form, "email");
  const password = rawField(form, "password");
  if (!email || !password) return { step: "password", email, error: "Enter your work email and password." };

  const res = await post("/api/v1/auth/staff/login", { email, password });
  if (!res?.ok) return { step: "password", email, error: await message(res) };
  const c = parseSuccess(challengeSchema, await res.json().catch(() => null));
  if (!c) return { step: "password", email, error: "Something went wrong. Try again." };
  await setChallenge(c.challenge);
  if (c.mfa === "VERIFY") return { step: "verify" };

  const setup = await post("/api/v1/auth/staff/mfa/setup", { challenge: c.challenge });
  if (!setup?.ok) return { step: "password", email, error: await message(setup) };
  const e = parseSuccess(enrolmentSchema, await setup.json().catch(() => null));
  if (!e) return { step: "password", email, error: "Something went wrong. Try again." };
  return { step: "setup", secret: e.secret, uri: e.otpauth_uri };
}

const sessionSchema = tokenPairSchema.extend({ password_change_required: z.boolean().default(false) });

async function verifyCode(state: LoginState, form: FormData): Promise<LoginState> {
  const code = field(form, "code").replaceAll(/\s/g, "");
  const jar = await cookies();
  const challenge = jar.get(CHALLENGE_COOKIE)?.value;
  if (!challenge) return { step: "password", error: "Your sign-in expired. Please start again." };
  if (!/^\d{6}$/.test(code))
    return { ...state, error: "Enter the 6-digit code from your authenticator app." };

  const res = await post("/api/v1/auth/staff/mfa/verify", { challenge, code });
  if (!res?.ok) {
    const error = await message(res);
    // An ended challenge means starting again; a wrong code may be retried.
    if (res?.status === 401 && error.toLowerCase().includes("start again")) {
      jar.delete(CHALLENGE_COOKIE);
      return { step: "password", error };
    }
    return { ...state, error };
  }
  const session = parseSuccess(sessionSchema, await res.json().catch(() => null));
  if (!session) return { step: "password", error: "Something went wrong. Try again." };
  jar.delete(CHALLENGE_COOKIE);
  await storeSession(session);
  redirect(session.password_change_required ? "/change-password" : safeRedirectPath(field(form, "next")));
}

/** One action for both steps, so the form keeps a single state. */
export async function login(state: LoginState, form: FormData): Promise<LoginState> {
  return form.get("stage") === "code" && state.step !== "password" ? verifyCode(state, form) : signIn(form);
}
