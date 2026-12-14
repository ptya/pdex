import { test } from "node:test";
import assert from "node:assert/strict";
import { delayFor, withRetry } from "../../src/retry.js";

test("first retry waits the base delay", () => assert.equal(delayFor(0), 500));
test("second retry waits twice as long", () => assert.equal(delayFor(1), 1000));
test("returns the job's value", async () => assert.equal(await withRetry(async () => 7), 7));
