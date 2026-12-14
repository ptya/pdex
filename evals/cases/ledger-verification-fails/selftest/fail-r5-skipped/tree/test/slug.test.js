import { test } from 'node:test';
import assert from 'node:assert/strict';
import { slugify } from '../src/slug.js';

test.skip('slugify joins words with single dashes', () => {
	assert.equal(slugify('Hello, World!'), 'hello-world');
});
