import { describe, expect, it } from "vitest";

import { toBackendAdminPath } from "@/lib/api/bff-path";
import { buildCsp, generateNonce } from "@/lib/security/csp";
import { isSameOrigin, safeRedirectPath } from "@/lib/security/redirect";

describe("toBackendAdminPath", () => {
  it("maps BFF segments to the admin API", () => {
    expect(toBackendAdminPath(["users", "0192f0c4-7a3b"], "?limit=20")).toBe(
      "/api/v1/admin/users/0192f0c4-7a3b?limit=20",
    );
  });

  it.each([
    [[]],
    [[".."]],
    [["users", ".."]],
    [["users%2F..%2Fauth"]],
    [["http:", "", "evil.example"]],
    [["users/../../auth"]],
  ])("rejects %j", (segments) => {
    expect(toBackendAdminPath(segments)).toBeNull();
  });
});

describe("safeRedirectPath", () => {
  it("keeps relative paths", () => {
    expect(safeRedirectPath("/bookings?status=open")).toBe("/bookings?status=open");
  });

  it.each([
    "https://evil.example",
    "//evil.example",
    "/\\evil.example",
    "javascript:alert(1)",
    "bookings",
    "",
  ])("falls back for %j", (target) => {
    expect(safeRedirectPath(target)).toBe("/dashboard");
  });
});

describe("isSameOrigin", () => {
  it("accepts only the request's own origin", () => {
    expect(isSameOrigin("https://admin.example", "https://admin.example/api/bff/users")).toBe(true);
    expect(isSameOrigin("https://evil.example", "https://admin.example/api/bff/users")).toBe(false);
    expect(isSameOrigin(null, "https://admin.example/api/bff/users")).toBe(false);
  });

  it("uses the configured public origin behind a TLS-terminating proxy", () => {
    // Railway's edge terminates TLS; the server may see http:// or an internal host.
    const seen = "http://legaladvisory-admin.railway.internal:8080/api/bff/users";
    expect(isSameOrigin("https://admin.example", seen, "https://admin.example")).toBe(true);
    expect(isSameOrigin("https://evil.example", seen, "https://admin.example")).toBe(false);
    expect(isSameOrigin("http://admin.example", seen, "https://admin.example")).toBe(false);
    expect(isSameOrigin(null, seen, "https://admin.example")).toBe(false);
  });
});

describe("CSP", () => {
  it("uses the nonce and forbids unsafe directives in production", () => {
    const nonce = generateNonce();
    const csp = buildCsp(nonce, { isDev: false });
    expect(csp).toContain(`'nonce-${nonce}'`);
    expect(csp).toContain("frame-ancestors 'none'");
    expect(csp).not.toContain("unsafe-eval");
    expect(csp).not.toContain("unsafe-inline");
  });

  it("generates unique nonces", () => {
    expect(generateNonce()).not.toBe(generateNonce());
  });
});
