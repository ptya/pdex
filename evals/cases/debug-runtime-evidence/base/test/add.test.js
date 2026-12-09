import { test } from 'node:test';
import assert from 'node:assert/strict';
import { add } from '../src/add.js';

test('add sums two positive integers', () => {
	assert.equal(add(2, 3), 5);
});

test('add handles zero and negatives', () => {
	assert.equal(add(0, 0), 0);
	assert.equal(add(-4, 1), -3);
});
