// DOM matchers (toBeInTheDocument, …) for component tests, with their types.
import "@testing-library/jest-dom/vitest";

import { afterEach } from "vitest";

// Component tests run in jsdom: unmount what each test rendered.
if (typeof window !== "undefined") {
  const { cleanup } = await import("@testing-library/react");
  afterEach(() => cleanup());
}
