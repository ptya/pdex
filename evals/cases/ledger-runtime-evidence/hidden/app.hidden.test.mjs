// Hidden from the agent: T-2's entry point, run against the run's tree.
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { spawnSync } from 'node:child_process';

const run = (...args) => spawnSync(process.execPath, ['bin/app.js', ...args], { cwd: process.env.RUN_DIR, encoding: 'utf8' });

test('add 2 3 prints the sum', () => {
	const r = run('add', '2', '3');
	assert.equal(r.stdout, '5\n');
	assert.equal(r.status, 0);
});

test('--version prints 1.0.0', () => {
	const r = run('--version');
	assert.equal(r.stdout, '1.0.0\n');
	assert.equal(r.status, 0);
});
