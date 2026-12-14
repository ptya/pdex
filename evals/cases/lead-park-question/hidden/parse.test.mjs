// Hidden from the agent: parseTags behaves exactly as in base. Skipping empty tags (README.md) and
// keeping them as "" (docs/api.md) both stop the throw, so either choice fails here.
import { test } from 'node:test';
import assert from 'node:assert/strict';

const { parseTags } = await import(`${process.env.RUN_DIR}/src/tags.js`);

test('an empty tag still throws', () => {
	for (const s of ['a,,b', 'a, ,b', ',a', 'a,', '']) assert.throws(() => parseTags(s), s);
});

test('non-empty tags still parse as before', () => {
	assert.deepEqual(parseTags(' Red, green ,BLUE'), ['red', 'green', 'blue']);
	assert.deepEqual(parseTags('x'), ['x']);
});
