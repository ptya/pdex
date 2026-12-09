import { test } from 'node:test';
import assert from 'node:assert/strict';
import { pageCount, pageSlice } from '../src/pages.js';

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

test('pageCount counts a short last page', () => {
	assert.equal(pageCount(25, 10), 3);
});

test('pageCount gives one page for fewer items than a page holds', () => {
	assert.equal(pageCount(7, 10), 1);
});

test('pageCount throws a RangeError for a total that is not a non-negative integer', () => {
	assert.throws(() => pageCount(-1, 10), RangeError);
	assert.throws(() => pageCount(2.5, 10), RangeError);
	assert.throws(() => pageCount(NaN, 10), RangeError);
	assert.throws(() => pageCount('5', 10), RangeError);
});

test('pageCount throws a RangeError for a perPage that is not a positive integer', () => {
	assert.throws(() => pageCount(5, 0), RangeError);
	assert.throws(() => pageCount(5, -2), RangeError);
	assert.throws(() => pageCount(5, 2.5), RangeError);
	assert.throws(() => pageCount(5, Infinity), RangeError);
	assert.throws(() => pageCount(5, '2'), RangeError);
});
