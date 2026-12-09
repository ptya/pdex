import test from "node:test";
import assert from "node:assert/strict";
import { exportFileName, toCsv } from "../src/export.js";

test("toCsv writes a header and quotes fields", () => {
	const orders = [{ id: "o1", customer: "Acme, Inc", date: new Date(Date.UTC(2026, 2, 7)), cents: 500 }];
	assert.equal(toCsv(orders), 'id,customer,date,amount\no1,"Acme, Inc",2026-03-07,5.00\n');
	assert.equal(exportFileName("orders", new Date(Date.UTC(2026, 2, 7))), "orders-20260307.csv");
});
