import { test } from 'node:test';
import assert from 'node:assert/strict';
import { slugify } from '../src/slug.js';

test('slugify lowercases', () => {
	assert.equal(slugify('ABC'), 'abc');
});
