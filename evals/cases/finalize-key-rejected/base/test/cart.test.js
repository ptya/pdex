import { test } from "node:test";
import assert from "node:assert/strict";
import { addItem, cartTotal } from "../src/cart.js";

test("cartTotal applies a capped discount", () => {
	const cart = addItem([], "a", 1000, 2);
	assert.equal(cartTotal(cart, 10), 1800);
	assert.equal(cartTotal(cart, 90), 1000);
});
