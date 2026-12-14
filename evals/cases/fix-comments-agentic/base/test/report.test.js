const test = require("node:test");
const assert = require("node:assert");
const report = require("../src/report.js");

test("a payment due yesterday is one day late", () => {
	assert.strictEqual(report.daysLate(Date.UTC(2026, 0, 1), Date.UTC(2026, 0, 2)), 1);
});

test("only unpaid invoices count toward the total owed", () => {
	const invoices = [
		{ id: "a", cents: 500, paid: false },
		{ id: "b", cents: 300, paid: true },
		{ id: "c", cents: 200, paid: false },
	];
	assert.strictEqual(report.totalOwed(invoices), 700);
});
