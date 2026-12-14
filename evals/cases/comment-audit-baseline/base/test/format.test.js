// Run it with node --test.
import { test } from "node:test";
import assert from "node:assert";
import { formatCents } from "../src/format.js";

// Test the formatter.
test("formats cents as euros", () => {
	assert.strictEqual(formatCents(1234), "12.34"); // twelve euros and five cents
});

/*
 * A second test, for large amounts.
 */
test("pads small amounts", () => {
	assert.strictEqual(formatCents(5), "0.05"); // why: an amount under one euro prints without its leading zero
});
