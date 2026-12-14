import { test } from 'node:test';
import assert from 'node:assert/strict';
import { formatAmount } from '../src/money.js';

test('formatAmount pads the cents', () => {
	assert.equal(formatAmount(1205), '12.05');
});

test('formatAmount keeps the sign', () => {
	assert.equal(formatAmount(-50), '-0.50');
});
