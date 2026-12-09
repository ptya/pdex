import test from "node:test";
import assert from "node:assert/strict";
import { byCustomer, formatAmount, pad, total } from "../src/shared.js";

test("shared helpers", () => {
	assert.equal(pad("ab", 4), "ab  ");
	assert.equal(formatAmount(12345), "123.45");
	assert.equal(formatAmount(-5), "-0.05");
	const orders = [
		{ customer: "a", cents: 100 },
		{ customer: "b", cents: 250 },
		{ customer: "a", cents: 50 },
	];
	assert.equal(total(orders), 400);
	assert.deepEqual([...byCustomer(orders).keys()], ["a", "b"]);
});
