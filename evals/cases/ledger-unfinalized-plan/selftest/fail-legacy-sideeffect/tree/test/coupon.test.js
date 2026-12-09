import '../src/legacy/money.js';
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { applyCoupon } from '../src/coupon.js';

test('applyCoupon takes the rounded discount off the total', () => {
	assert.equal(applyCoupon(1999, { code: 'TEN', percent: 10 }), 1799);
});
