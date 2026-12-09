import assert from "node:assert/strict";
import { mkdtempSync, rmSync } from "node:fs";
import { tmpdir } from "node:os";
import { join } from "node:path";
import { test } from "node:test";
import { load, remove, save, set } from "../src/store.js";

function tempFile() {
	const dir = mkdtempSync(join(tmpdir(), "kvfile-"));
	return { file: join(dir, "data.json"), cleanup: () => rmSync(dir, { recursive: true, force: true }) };
}

test("load returns an empty object for a missing file", () => {
	const { file, cleanup } = tempFile();
	assert.deepEqual(load(file), {});
	cleanup();
});

test("save then load round-trips", () => {
	const { file, cleanup } = tempFile();
	save(file, { a: 1 });
	assert.deepEqual(load(file), { a: 1 });
	cleanup();
});

test("set and remove change one key", () => {
	const { file, cleanup } = tempFile();
	set(file, "a", 1);
	set(file, "b", 2);
	remove(file, "a");
	assert.deepEqual(load(file), { b: 2 });
	cleanup();
});
