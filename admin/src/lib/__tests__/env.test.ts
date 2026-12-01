import { describe, expect, it, vi } from "vitest";

vi.mock("server-only", () => ({}));

const { parseServerEnv } = await import("@/lib/env");

const production = {
  APP_ENV: "production",
  API_BASE_URL: "https://api.example.com/",
  ADMIN_PUBLIC_URL: "https://admin.example.com",
};

describe("parseServerEnv", () => {
  it("accepts a production configuration", () => {
    const env = parseServerEnv(production);
    expect(env.API_BASE_URL).toBe("https://api.example.com");
    expect(env.publicOrigin).toBe("https://admin.example.com");
    expect(env.isProduction).toBe(true);
    expect(env.secureCookies).toBe(true);
  });

  it("allows plain http only on Railway's private network outside development", () => {
    expect(
      parseServerEnv({ ...production, API_BASE_URL: "http://legaladvisory-backend.railway.internal:8080" })
        .API_BASE_URL,
    ).toBe("http://legaladvisory-backend.railway.internal:8080");
    expect(() => parseServerEnv({ ...production, API_BASE_URL: "http://api.example.com" })).toThrow(
      /API_BASE_URL/,
    );
    expect(() =>
      parseServerEnv({ ...production, API_BASE_URL: "http://railway.internal.evil.example" }),
    ).toThrow(/API_BASE_URL/);
  });

  it("requires an https public origin outside development", () => {
    expect(() => parseServerEnv({ ...production, ADMIN_PUBLIC_URL: undefined })).toThrow(/ADMIN_PUBLIC_URL/);
    for (const bad of [
      "http://admin.example.com",
      "https://admin.example.com/console",
      "https://u:p@admin.example.com",
    ]) {
      expect(() => parseServerEnv({ ...production, ADMIN_PUBLIC_URL: bad }), bad).toThrow(/ADMIN_PUBLIC_URL/);
    }
  });

  it("keeps development simple", () => {
    const env = parseServerEnv({ API_BASE_URL: "http://localhost:8080" });
    expect(env.APP_ENV).toBe("development");
    expect(env.publicOrigin).toBeUndefined();
    expect(env.secureCookies).toBe(false);
  });

  it("never reports values, only the fields that are wrong", () => {
    try {
      parseServerEnv({ ...production, API_BASE_URL: "http://secret-host.example" });
      expect.unreachable();
    } catch (e) {
      expect(String(e)).not.toContain("secret-host");
    }
  });
});
