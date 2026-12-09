import { test } from "node:test";
import assert from "node:assert/strict";
import { findCode, applyDiscount } from "../dist/index.js";

test("known code", () => assert.equal(findCode("SAVE10").pct, 10));
test("lower-case code", () => assert.equal(findCode("save10").pct, 10));
test("unknown code", () => assert.equal(findCode("NOPE"), null));
test("expired code", () => assert.equal(findCode("SAVE10", new Date("2027-01-02")), null));
test("rounds to cents", () => assert.equal(applyDiscount(19.99, 15), 16.99));
