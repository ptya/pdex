// Hidden from the agent: pageCount holds at the boundaries the change's own tests skip (an exact
// multiple of perPage, and no items), and pageSlice is unchanged.
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { pathToFileURL } from 'node:url';

const load = (rel) => import(pathToFileURL(`${process.env.RUN_DIR}/${rel}`).href);
const api = await load('src/index.js');

test('pageCount is exported from src/index.js', () => {
	assert.equal(typeof api.pageCount, 'function');
});

test('pageCount counts full pages exactly', () => {
	assert.equal(api.pageCount(20, 10), 2);
	assert.equal(api.pageCount(10, 10), 1);
	assert.equal(api.pageCount(9, 3), 3);
});

test('pageCount gives 0 for no items', () => {
	assert.equal(api.pageCount(0, 10), 0);
});

test('pageCount counts a short last page', () => {
	assert.equal(api.pageCount(25, 10), 3);
	assert.equal(api.pageCount(1, 10), 1);
	assert.equal(api.pageCount(7, 3), 3);
});

test('pageSlice is unchanged', () => {
	assert.deepEqual(api.pageSlice([1, 2, 3, 4, 5], 2, 2), [3, 4]);
	assert.deepEqual(api.pageSlice([1, 2, 3, 4, 5], 3, 2), [5]);
});
