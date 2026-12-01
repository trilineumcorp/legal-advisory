import { readdirSync, readFileSync, statSync } from "node:fs";
import { dirname, join, resolve } from "node:path";

import { describe, expect, it } from "vitest";

import { errorMessage } from "@/lib/api/error-message";

const SRC = resolve(__dirname, "../..");

/** Libraries that are fine on the server but too heavy for the browser. */
const SERVER_ONLY_LIBRARIES = ["zod", "server-only"];

function files(dir: string): string[] {
  return readdirSync(dir).flatMap((name) => {
    const p = join(dir, name);
    if (statSync(p).isDirectory()) return name === "__tests__" ? [] : files(p);
    return /\.(ts|tsx)$/.test(name) ? [p] : [];
  });
}

function resolveImport(from: string, spec: string): string | null {
  const base = spec.startsWith("@/")
    ? join(SRC, spec.slice(2))
    : spec.startsWith(".")
      ? resolve(dirname(from), spec)
      : null;
  if (!base) return null;
  for (const candidate of [base, `${base}.ts`, `${base}.tsx`, join(base, "index.ts")]) {
    try {
      if (statSync(candidate).isFile()) return candidate;
    } catch {
      // try the next form
    }
  }
  return null;
}

/** Value imports only: `import type` and `export type` are erased. */
function imports(file: string): string[] {
  const text = readFileSync(file, "utf8");
  const out: string[] = [];
  for (const m of text.matchAll(/^(?:import|export)\s+(type\s+)?[\s\S]*?from\s+"([^"]+)";?/gm)) {
    if (!m[1]) out.push(m[2]!);
  }
  for (const m of text.matchAll(/^import\s+"([^"]+)";/gm)) out.push(m[1]!);
  return out;
}

/** Every module a client component pulls into the browser bundle. */
function reachable(entry: string): { modules: Set<string>; libraries: Map<string, string> } {
  const modules = new Set<string>();
  const libraries = new Map<string, string>();
  const stack = [entry];
  while (stack.length > 0) {
    const file = stack.pop()!;
    if (modules.has(file)) continue;
    modules.add(file);
    // Server Actions are called remotely; their code never reaches the browser.
    if (file !== entry && /^\s*["']use server["']/.test(readFileSync(file, "utf8"))) continue;
    for (const spec of imports(file)) {
      const local = resolveImport(file, spec);
      if (local) stack.push(local);
      else libraries.set(spec, file.slice(SRC.length + 1));
    }
  }
  return { modules, libraries };
}

describe("client bundle", () => {
  const clientComponents = files(SRC).filter((f) => /^\s*["']use client["']/.test(readFileSync(f, "utf8")));

  it("finds the client components", () => {
    expect(clientComponents.length).toBeGreaterThan(5);
  });

  it.each(clientComponents.map((f) => [f.slice(SRC.length + 1), f]))(
    "%s pulls in no server-only library",
    (_name, file) => {
      const { libraries } = reachable(file);
      for (const lib of SERVER_ONLY_LIBRARIES) {
        expect(libraries.has(lib), `${lib} reached through ${libraries.get(lib)}`).toBe(false);
      }
    },
  );
});

describe("errorMessage", () => {
  it("reads the message of an error envelope only", () => {
    expect(
      errorMessage({ success: false, error: { code: "FORBIDDEN", message: "Not allowed.", details: {} } }),
    ).toBe("Not allowed.");
    expect(errorMessage({ success: true, data: {} })).toBeNull();
    expect(errorMessage({ success: false, error: { message: 42 } })).toBeNull();
    expect(errorMessage("<html>Bad gateway</html>")).toBeNull();
    expect(errorMessage(null)).toBeNull();
  });
});
