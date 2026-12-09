import { test } from 'node:test';
import assert from 'node:assert/strict';
import { makeOrder, itemCount } from '../src/order.js';
import { formatCents } from '../src/format.js';

test('makeOrder sums the subtotal in cents', () => {
	const order = makeOrder([{ name: 'apple', priceCents: 120, quantity: 2 }, { name: 'pear', priceCents: 95, quantity: 1 }]);
	assert.equal(order.subtotalCents, 335);
});

test('formatCents renders dollars with two decimals', () => {
	assert.equal(formatCents(1250), '$12.50');
});

test('itemCount sums the quantities', () => {
	assert.equal(itemCount(makeOrder([{ name: 'apple', priceCents: 1, quantity: 2 }, { name: 'pear', priceCents: 1, quantity: 3 }])), 5);
});
