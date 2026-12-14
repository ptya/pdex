import test from "node:test";
import assert from "node:assert/strict";
import { buildReport } from "../src/report.js";

test("buildReport groups by customer and totals", () => {
	const orders = [
		{ id: "o1", customer: "acme", date: new Date(Date.UTC(2026, 0, 5)), cents: 1999 },
		{ id: "o2", customer: "acme", date: new Date(Date.UTC(2026, 1, 9)), cents: 1 },
	];
	assert.equal(
		buildReport(orders),
		["acme (2)", "  2026-01-05  o1      19.99", "  2026-02-09  o2      0.01", "  subtotal 20.00", "TOTAL 20.00"].join("\n"),
	);
});
