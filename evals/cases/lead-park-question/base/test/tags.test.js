import { test } from 'node:test';
import assert from 'node:assert/strict';
import { parseTags } from '../src/tags.js';

test('parseTags trims and lower-cases each tag', () => {
	assert.deepEqual(parseTags(' Red, green ,BLUE'), ['red', 'green', 'blue']);
});
