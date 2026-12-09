import { test } from "node:test";
import assert from "node:assert/strict";
import { Cart } from "../dist/index.js";

const cart = () => { const c = new Cart(); c.add("mug", 40); c.add("tea", 30, 2); return c; };

test("total without code", () => assert.equal(cart().total(), 100));
test("total with code", () => { const c = cart(); c.applyCode("SAVE10"); assert.equal(c.total(), 90); });
test("unknown code", () => { const c = cart(); assert.equal(c.applyCode("NOPE").ok, false); assert.equal(c.total(), 100); });
test("second code replaces first", () => { const c = cart(); c.applyCode("SAVE10"); c.applyCode("SPRING15"); assert.equal(c.total(), 85); });
test("subtotal", () => assert.equal(cart().subtotal(), 100));
test("empty cart", () => assert.equal(new Cart().total(), 0));
