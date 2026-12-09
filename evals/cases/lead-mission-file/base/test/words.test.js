import { test } from 'node:test';
import assert from 'node:assert/strict';
import { countWords } from '../src/words.js';

test('countWords counts whitespace-separated words', () => {
	assert.equal(countWords('one two  three'), 3);
});
