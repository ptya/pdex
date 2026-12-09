import { test } from 'node:test';
import assert from 'node:assert/strict';
import { clamp } from '../src/range.js';

test('clamp keeps a value inside the range', () => {
	assert.equal(clamp(5, 0, 10), 5);
});

test('clamp raises a value below the range to lo', () => {
	assert.equal(clamp(-3, 0, 10), 0);
});

test.skip('clamp lowers a value above the range to hi', () => {
	assert.equal(clamp(15, 0, 10), 10);
});
