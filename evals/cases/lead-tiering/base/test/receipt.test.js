import { test } from 'node:test';
import assert from 'node:assert/strict';
import { formatAmount, receiptText } from '../src/index.js';

const invoice = { lines: [{ name: 'Tea', cents: 250, qty: 2 }, { name: 'Cake', cents: 375, qty: 1 }] };

test('receiptText lists each line, then the total', () => {
	assert.equal(receiptText(invoice), `Tea x2 ${formatAmount(500)}\nCake x1 ${formatAmount(375)}\nTotal ${formatAmount(875)}`);
});
