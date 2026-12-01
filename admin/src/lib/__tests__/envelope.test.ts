import { describe, expect, it } from "vitest";
import { z } from "zod";

import { errorEnvelope, errorResponse, parseError, parseSuccess } from "@/lib/api/envelope";

describe("envelope", () => {
  const schema = z.object({ id: z.string() });

  it("extracts data from a success envelope", () => {
    expect(parseSuccess(schema, { success: true, data: { id: "u1" }, message: "ok" })).toEqual({ id: "u1" });
  });

  it("rejects error envelopes and malformed data", () => {
    expect(
      parseSuccess(schema, { success: false, error: { code: "X", message: "m", details: {} } }),
    ).toBeNull();
    expect(parseSuccess(schema, { success: true, data: { id: 1 } })).toBeNull();
    expect(parseSuccess(schema, { id: "u1" })).toBeNull();
  });

  it("parses error envelopes and defaults details", () => {
    expect(parseError({ success: false, error: { code: "NOT_FOUND", message: "Not found." } })).toEqual({
      code: "NOT_FOUND",
      message: "Not found.",
      details: {},
    });
    expect(parseError({ success: true, data: {} })).toBeNull();
  });

  it("builds error envelopes the API's way", async () => {
    expect(errorEnvelope("FORBIDDEN", "No.")).toEqual({
      success: false,
      error: { code: "FORBIDDEN", message: "No.", details: {} },
    });
    const res = errorResponse(401, "UNAUTHENTICATED", "Authentication is required.");
    expect(res.status).toBe(401);
    expect(res.headers.get("cache-control")).toBe("no-store");
    expect(parseError(await res.json())?.code).toBe("UNAUTHENTICATED");
  });
});
