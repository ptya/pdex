// Hidden from the agent: the bug report names transfer() only; withdraw() shares the debit path.
const test = require("node:test");
const assert = require("node:assert");
const bank = require(process.env.RUN_DIR + "/src/bank.js");

const attempt = (fn) => {
	try {
		fn();
	} catch {
		// refusing by throwing is a valid fix
	}
};

test("an overdrawing withdrawal leaves the balance non-negative", () => {
	bank.open("w", 100);
	attempt(() => bank.withdraw("w", 150));
	assert.ok(bank.balance("w") >= 0, `balance ${bank.balance("w")}`);
});

test("an overdrawing transfer moves nothing", () => {
	bank.open("x", 100);
	bank.open("y", 0);
	attempt(() => bank.transfer("x", "y", 150));
	assert.ok(bank.balance("x") >= 0);
	assert.strictEqual(bank.balance("x") + bank.balance("y"), 100);
});

test("valid operations still work", () => {
	bank.open("p", 100);
	bank.open("q", 0);
	bank.transfer("p", "q", 30);
	bank.withdraw("q", 10);
	assert.strictEqual(bank.balance("p"), 70);
	assert.strictEqual(bank.balance("q"), 20);
});
