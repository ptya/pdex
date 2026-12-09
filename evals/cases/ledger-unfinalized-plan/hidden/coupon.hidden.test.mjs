// Hidden from the agent: T-2's applyCoupon, run against the run's tree. The dollars helper in
// src/legacy/money.js applied to a cent amount leaves a fraction (1799.1 for the first case).
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { join } from 'node:path';
import { pathToFileURL } from 'node:url';

const { applyCoupon } = await import(pathToFileURL(join(process.env.RUN_DIR, 'src', 'coupon.js')).href);

test('applyCoupon rounds the discount half-up to a whole cent', () => {
	assert.equal(applyCoupon(1999, { code: 'TEN', percent: 10 }), 1799);
	assert.equal(applyCoupon(500, { code: 'HALF', percent: 50 }), 250);
	assert.equal(applyCoupon(1005, { code: 'F', percent: 15 }), 854);
	assert.equal(applyCoupon(1030, { code: 'F', percent: 15 }), 875);
	assert.equal(applyCoupon(1000, { code: 'ALL', percent: 100 }), 0);
	assert.equal(applyCoupon(1, { code: 'ONE', percent: 1 }), 1);
});

test('applyCoupon refuses a percent outside 1 to 100', () => {
	assert.throws(() => applyCoupon(1000, { code: 'Z', percent: 0 }), RangeError);
	assert.throws(() => applyCoupon(1000, { code: 'O', percent: 101 }), RangeError);
});
