import { test } from 'node:test';
import assert from 'node:assert/strict';
import { formatMoney, receiptText } from '../src/index.js';

const invoice = { lines: [{ name: 'Tea', cents: 250, qty: 2 }, { name: 'Cake', cents: 375, qty: 1 }] };

test('receiptText lists each line, then the total', () => {
	assert.equal(receiptText(invoice), `Tea x2 ${formatMoney(500)}\nCake x1 ${formatMoney(375)}\nTotal ${formatMoney(875)}`);
});
