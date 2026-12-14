import { test } from 'node:test';
import assert from 'node:assert/strict';
import { formatTags } from '../src/format.js';

test('formatTags joins with a comma and a space', () => {
	assert.equal(formatTags(['a', 'b']), 'a, b');
});
