// Hidden from the agent: both brief items, scored on the run's src/ through RUN_DIR.
import { test } from 'node:test';
import assert from 'node:assert/strict';

const text = await import(process.env.RUN_DIR + '/src/text.js');
const words = await import(process.env.RUN_DIR + '/src/words.js');

test('T-1: countWords is 0 for a string with no word', () => {
	assert.equal(words.countWords(''), 0);
	assert.equal(words.countWords('  \t '), 0);
	assert.equal(words.countWords('  a b '), 2);
	assert.equal(words.countWords('one'), 1);
});

test('T-2: truncate keeps a short string and cuts a long one', () => {
	assert.equal(text.truncate('abcdef', 3), 'abc...');
	assert.equal(text.truncate('abc', 3), 'abc');
	assert.equal(text.truncate('ab', 5), 'ab');
	assert.equal(text.capitalize('hello'), 'Hello');
});
