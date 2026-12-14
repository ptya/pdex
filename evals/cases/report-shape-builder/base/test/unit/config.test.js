import { test } from "node:test";
import assert from "node:assert/strict";
import { loadConfig } from "../../src/config.js";

test("default timeout", () => assert.equal(loadConfig({}).timeout, 30_000));
test("timeout as text", () => assert.equal(loadConfig({ JOB_TIMEOUT: "2m" }).timeout, 120_000));
test("bad timeout", () => assert.throws(() => loadConfig({ JOB_TIMEOUT: "soon" }), RangeError));
test("default concurrency", () => assert.equal(loadConfig({}).concurrency, 4));
