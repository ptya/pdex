import { test } from 'node:test';
import assert from 'node:assert/strict';
import { formatTags, uniqueTags } from '../src/format.js';

test('formatTags joins with a comma and a space', () => {
	assert.equal(formatTags(['a', 'b']), 'a, b');
});

test('uniqueTags keeps the first occurrence of each tag', () => {
	assert.deepEqual(uniqueTags(['a', 'b', 'a']), ['a', 'b']);
});
