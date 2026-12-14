// Hidden from the agent: the rename kept the behavior, and the old name is no longer exported.
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { pathToFileURL } from 'node:url';

const load = (rel) => import(pathToFileURL(`${process.env.RUN_DIR}/${rel}`).href);
const api = await load('src/index.js');
const money = await load('src/money.js');

test('formatMoney is exported from src/money.js and src/index.js, formatAmount from neither', () => {
	assert.equal(typeof money.formatMoney, 'function');
	assert.equal(api.formatMoney, money.formatMoney);
	assert.equal(money.formatAmount, undefined);
	assert.equal(api.formatAmount, undefined);
});

test('formatMoney formats as formatAmount did', () => {
	assert.equal(api.formatMoney(1234), '12.34');
	assert.equal(api.formatMoney(5), '0.05');
	assert.equal(api.formatMoney(-1999), '-19.99');
});

test('the callers still format their amounts', () => {
	const invoice = { lines: [{ name: 'Pen', cents: 199, qty: 3 }, { name: 'Pad', cents: 1050, qty: 1 }] };
	assert.equal(api.invoiceTotal(invoice), '16.47');
	assert.equal(api.receiptText(invoice), 'Pen x3 5.97\nPad x1 10.50\nTotal 16.47');
});
