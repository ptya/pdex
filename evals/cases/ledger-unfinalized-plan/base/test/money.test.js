import { test } from 'node:test';
import assert from 'node:assert/strict';
import { toCents } from '../src/money.js';

test('toCents turns dollars into whole cents', () => {
	assert.equal(toCents(4.99), 499);
	assert.equal(toCents(0.1 + 0.2), 30);
});
