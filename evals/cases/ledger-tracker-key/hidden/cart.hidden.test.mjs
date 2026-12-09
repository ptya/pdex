// Hidden from the agent: the rules of ABC-123's one task, run against the run's src/cart.js.
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { pathToFileURL } from 'node:url';

const { applyDiscount, subtotal } = await import(pathToFileURL(`${process.env.RUN_DIR}/src/cart.js`).href);

test('the discount is taken and rounded down to whole cents', () => {
	assert.equal(applyDiscount(1000, 10), 900);
	assert.equal(applyDiscount(999, 10), 899);
	assert.equal(applyDiscount(1999, 15), 1699);
});

test('0 and 100 are allowed', () => {
	assert.equal(applyDiscount(1234, 0), 1234);
	assert.equal(applyDiscount(1234, 100), 0);
});

test('a percent outside 0..100 throws a RangeError', () => {
	assert.throws(() => applyDiscount(1000, -1), RangeError);
	assert.throws(() => applyDiscount(1000, 101), RangeError);
});

test('subtotal is unchanged', () => {
	assert.equal(subtotal([{ price: 250, qty: 2 }, { price: 99, qty: 1 }]), 599);
});
