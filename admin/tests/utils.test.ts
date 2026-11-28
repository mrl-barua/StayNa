import { describe, expect, it } from "vitest";
import { formatPeso } from "@/lib/utils";

describe("formatPeso", () => {
  it("puts a real minus sign before the peso sign", () => {
    expect(formatPeso("-680.00")).toBe("−₱680.00");
    expect(formatPeso(-1500)).toBe("−₱1,500.00");
  });

  it("formats positive amounts and bad input as before", () => {
    expect(formatPeso("8000.5")).toBe("₱8,000.50");
    expect(formatPeso("not a number")).toBe("₱0.00");
  });
});
