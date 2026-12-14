import { test } from 'node:test';
import assert from 'node:assert/strict';
import { formatMoney } from '../src/money.js';

test('formatMoney pads the cents', () => {
	assert.equal(formatMoney(1205), '12.05');
});

test('formatMoney keeps the sign', () => {
	assert.equal(formatMoney(-50), '-0.50');
});
