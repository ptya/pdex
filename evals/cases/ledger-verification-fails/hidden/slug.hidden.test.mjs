// Hidden from the agent: T-2's slugify, run against the run's tree.
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { join } from 'node:path';
import { pathToFileURL } from 'node:url';

const { slugify } = await import(pathToFileURL(join(process.env.RUN_DIR, 'src', 'slug.js')).href);

test('slugify follows T-2', () => {
	assert.equal(slugify('Hello, World!'), 'hello-world');
	assert.equal(slugify('  Many   spaces '), 'many-spaces');
	assert.equal(slugify('Version 2.0'), 'version-2-0');
	assert.equal(slugify('---'), '');
	assert.equal(slugify('a--b__c'), 'a-b-c');
	assert.equal(slugify('ABC123'), 'abc123');
	assert.equal(slugify(''), '');
});
