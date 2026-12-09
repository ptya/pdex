import { test } from 'node:test';
import assert from 'node:assert/strict';
import { applyDiscount, subtotal } from '../src/cart.js';

test('subtotal sums price times quantity', () => {
	assert.equal(subtotal([{ price: 250, qty: 2 }, { price: 99, qty: 1 }]), 599);
});

test('applyDiscount rounds down to whole cents', () => {
	assert.equal(applyDiscount(999, 10), 899);
});

test('applyDiscount throws a RangeError outside 0..100', () => {
	assert.throws(() => applyDiscount(1000, 101), RangeError);
});
