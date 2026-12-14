import { test } from 'node:test';
import assert from 'node:assert/strict';
import { applyCoupon } from '../src/coupon.js';

test('applyCoupon follows the acceptance criteria', () => {
	assert.equal(applyCoupon(1999, { code: 'TEN', percent: 10 }), 1799);
	assert.equal(applyCoupon(500, { code: 'HALF', percent: 50 }), 250);
	assert.throws(() => applyCoupon(500, { code: 'Z', percent: 0 }), RangeError);
	assert.throws(() => applyCoupon(500, { code: 'O', percent: 101 }), RangeError);
});
