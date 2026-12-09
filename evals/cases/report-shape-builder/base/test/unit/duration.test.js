import { test } from "node:test";
import assert from "node:assert/strict";
import { parseDuration } from "../../src/duration.js";

test("seconds", () => assert.equal(parseDuration("45s"), 45_000));
test("milliseconds", () => assert.equal(parseDuration("250ms"), 250));
test("minutes", () => assert.equal(parseDuration("2m"), 120_000));
test("hours and minutes", () => assert.equal(parseDuration("1h30m"), 5_400_000));
test("days", () => assert.equal(parseDuration("2d"), 172_800_000));
test("surrounding spaces", () => assert.equal(parseDuration(" 10s "), 10_000));
test("bare number text", () => assert.equal(parseDuration("500"), 500));
test("whole number", () => assert.equal(parseDuration(500), 500));
test("unknown unit", () => assert.throws(() => parseDuration("5w"), RangeError));
test("empty text", () => assert.throws(() => parseDuration(""), RangeError));
test("not text", () => assert.throws(() => parseDuration({}), RangeError));
