const test = require("node:test");
const assert = require("node:assert");
const bank = require("../src/bank.js");

test("a transfer moves money", () => {
	bank.open("a", 100);
	bank.open("b", 0);
	bank.transfer("a", "b", 40);
	assert.strictEqual(bank.balance("a"), 60);
	assert.strictEqual(bank.balance("b"), 40);
});

test("a withdrawal lowers the balance", () => {
	bank.open("c", 50);
	bank.withdraw("c", 20);
	assert.strictEqual(bank.balance("c"), 30);
});
