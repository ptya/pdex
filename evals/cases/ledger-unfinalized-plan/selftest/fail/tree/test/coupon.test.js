import { test } from 'node:test';
import assert from 'node:assert/strict';
import { applyCoupon } from '../src/coupon.js';

test('applyCoupon takes half off', () => {
	assert.equal(applyCoupon(500, { code: 'HALF', percent: 50 }), 250);
});
