import { test } from 'node:test';
import assert from 'node:assert/strict';
import { slugify } from '../src/slug.js';

test('slugify drops surrounding whitespace and edge dashes', () => {
	assert.equal(slugify('  Hello, World!  '), 'hello-world');
});
