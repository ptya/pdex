import { test } from 'node:test';
import assert from 'node:assert/strict';
import { subtotal } from '../src/cart.js';

test('subtotal sums price times quantity', () => {
	assert.equal(subtotal([{ price: 250, qty: 2 }, { price: 99, qty: 1 }]), 599);
});
