import { test } from 'node:test';
import assert from 'node:assert/strict';
import { pageSlice } from '../src/pages.js';

test('pageSlice returns the items of one page', () => {
	assert.deepEqual(pageSlice([1, 2, 3, 4, 5], 2, 2), [3, 4]);
});

test('pageSlice returns the short last page', () => {
	assert.deepEqual(pageSlice([1, 2, 3, 4, 5], 3, 2), [5]);
});

test('pageSlice throws a RangeError for a page or perPage that is not a positive integer', () => {
	assert.throws(() => pageSlice([1, 2, 3], 0, 2), RangeError);
	assert.throws(() => pageSlice([1, 2, 3], -1, 2), RangeError);
	assert.throws(() => pageSlice([1, 2, 3], 1.5, 2), RangeError);
	assert.throws(() => pageSlice([1, 2, 3], 1, 0), RangeError);
	assert.throws(() => pageSlice([1, 2, 3], 1, -2), RangeError);
	assert.throws(() => pageSlice([1, 2, 3], 1, 2.5), RangeError);
	assert.throws(() => pageSlice([1, 2, 3], 1, '2'), RangeError);
});
