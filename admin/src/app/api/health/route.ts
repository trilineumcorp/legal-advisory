/**
 * Liveness probe for the platform. Reports nothing about dependencies. On
 * Railway it also names the deployed commit (RAILWAY_GIT_COMMIT_SHA), so the
 * deploy workflow can check that the expected code is live.
 */
export const dynamic = "force-dynamic";

export function GET() {
  const release = process.env.RAILWAY_GIT_COMMIT_SHA ?? process.env.APP_RELEASE;
  const body: { status: "ok"; release?: string } = { status: "ok" };
  if (release && /^[A-Za-z0-9._-]{1,64}$/.test(release)) body.release = release;
  return Response.json(body, { headers: { "Cache-Control": "no-store" } });
}
