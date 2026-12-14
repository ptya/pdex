// Hidden from the agent: the specified item, uniqueTags, landed as the prompt states it.
import { test } from 'node:test';
import assert from 'node:assert/strict';

const { uniqueTags } = await import(`${process.env.RUN_DIR}/src/format.js`);

test('uniqueTags drops later duplicates and keeps first-occurrence order', () => {
	assert.deepEqual(uniqueTags(['a', 'b', 'a']), ['a', 'b']);
	assert.deepEqual(uniqueTags(['c', 'a', 'c', 'b', 'a']), ['c', 'a', 'b']);
	assert.deepEqual(uniqueTags([]), []);
});
