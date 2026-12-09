/** Thresholding. Every branch that decides what a caller does with an item. */
import { test } from "node:test";
import assert from "node:assert/strict";
import { judge } from "../gate.ts";
import type { Item, Pack } from "../types.ts";

const choicePack: Pack = {
	id: "t", title: "t", model: "jev-1.13.0", minConfidence: 0.6,
	questions: { verdict: { type: "choice", instructions: "q", criteria: { good: "g", bad: "b" } } },
	verdict: { kind: "choice", question: "verdict", map: { good: "pass", bad: "fail" }, belowConfidence: "review" },
};
const noulPack: Pack = {
	id: "n", title: "n", model: "jev-1.13.0", minConfidence: 0.5,
	questions: { a: { type: "noul", instructions: "a" }, b: { type: "noul", instructions: "b" } },
	verdict: { kind: "nouls", failBelow: { a: 0.5, b: 0.5 }, onFail: "fail" },
};
const item: Item = { id: "i", where: "w", claim: "c", state: {} };
const ch = (choice: string, confidence: number) => ({
	verdict: { type: "choice", choice, confidence, probabilities: { good: choice === "good" ? confidence : 1 - confidence, bad: choice === "bad" ? confidence : 1 - confidence } },
});

test("a confident mapped choice takes its mapped outcome", () => {
	assert.equal(judge(choicePack, item, ch("good", 0.9)).outcome, "pass");
	assert.equal(judge(choicePack, item, ch("bad", 0.9)).outcome, "fail");
});

test("a pass floor lowers the bar for a passing choice only; an action keeps the main floor", () => {
	const split: Pack = { ...choicePack, minConfidence: 0.5, minConfidenceToPass: 0.3 };
	assert.equal(judge(split, item, ch("good", 0.4)).outcome, "pass");
	assert.equal(judge(split, item, ch("good", 0.2)).outcome, "review");
	assert.match(judge(split, item, ch("good", 0.2)).detail, /under the 0.3 floor/);
	assert.equal(judge(split, item, ch("bad", 0.4)).outcome, "review");
	assert.match(judge(split, item, ch("bad", 0.4)).detail, /under the 0.5 floor/);
});

test("below the floor the item is handed back, never acted on", () => {
	const j = judge(choicePack, item, ch("bad", 0.4));
	assert.equal(j.outcome, "review");
	assert.match(j.detail, /under the 0.6 floor/);
});

test("the floor is exclusive at its own value", () => {
	assert.equal(judge(choicePack, item, ch("good", 0.6)).outcome, "pass");
	assert.equal(judge(choicePack, item, ch("good", 0.599)).outcome, "review");
});

test("a noul under any floor fails and the detail names which", () => {
	const j = judge(noulPack, item, { a: { type: "noul", noul: 0.9 }, b: { type: "noul", noul: 0.2 } });
	assert.equal(j.outcome, "fail");
	assert.match(j.detail, /b=0\.20/);
	assert.ok(!j.detail.includes("a="), "a met its floor and must not be reported as failing");
});

test("all nouls above their floors passes", () => {
	assert.equal(judge(noulPack, item, { a: { type: "noul", noul: 0.8 }, b: { type: "noul", noul: 0.51 } }).outcome, "pass");
});

const allPack: Pack = {
	...noulPack,
	id: "all",
	verdict: { kind: "nouls", mode: "all", failBelow: { a: 0.5, b: 0.5 }, onFail: "fail", failLabel: "neither" },
};
const nouls = (a: number, b: number) => ({ a: { type: "noul", noul: a }, b: { type: "noul", noul: b } });

test("under mode all, one floor met is a pass labelled with the floor that carried it", () => {
	const j = judge(allPack, item, nouls(0.2, 0.8));
	assert.equal(j.outcome, "pass");
	assert.equal(j.label, "b");
	assert.match(j.detail, /b=0\.80/);
	assert.ok(!j.detail.includes("a="), "the missed floor is not the finding under all");
	assert.equal(judge(allPack, item, nouls(0.9, 0.1)).label, "a");
});

test("under mode all, every floor met names them all", () => {
	assert.equal(judge(allPack, item, nouls(0.9, 0.7)).label, "a b");
});

test("under mode all, every floor missed fails under the pack's own label and names each miss", () => {
	const j = judge(allPack, item, nouls(0.2, 0.3));
	assert.equal(j.outcome, "fail");
	assert.equal(j.label, "neither");
	assert.match(j.detail, /a=0\.20/);
	assert.match(j.detail, /b=0\.30/);
});

test("mode any is the default and one miss still fails it, under the default label", () => {
	const j = judge(noulPack, item, nouls(0.2, 0.8));
	assert.equal(j.outcome, "fail");
	assert.equal(j.label, "below floor");
	assert.equal(judge({ ...noulPack, verdict: { ...noulPack.verdict, mode: "any" } as Pack["verdict"] }, item, nouls(0.2, 0.8)).outcome, "fail");
});

test("a failLabel applies under mode any too", () => {
	const p: Pack = { ...noulPack, verdict: { kind: "nouls", failBelow: { a: 0.5, b: 0.5 }, onFail: "review", failLabel: "conflict" } };
	assert.equal(judge(p, item, nouls(0.2, 0.8)).label, "conflict");
});

test("an unknown nouls mode is a pack defect, not a silent any", () => {
	const p = { ...noulPack, verdict: { ...noulPack.verdict, mode: "some" } } as unknown as Pack;
	assert.throws(() => judge(p, item, nouls(0.9, 0.9)), /unknown nouls mode/);
});

test("a code-decided item never reaches the model's verdict", () => {
	const decided: Item = { ...item, decided: { outcome: "fail", label: "no such file", detail: "gone" } };
	assert.equal(judge(choicePack, decided, ch("good", 1)).outcome, "fail");
});

test("a missing answer is unverified, never pass", () => {
	const j = judge(choicePack, item, null);
	assert.equal(j.outcome, "unverified");
	assert.notEqual(j.outcome as string, "pass");
});

test("an option the pack does not map is an error, not a silent pass", () => {
	assert.throws(() => judge(choicePack, item, ch("sideways", 0.9)), /no outcome for choice/);
});

test("a wrong answer type is an error, not a silent pass", () => {
	assert.throws(() => judge(choicePack, item, { verdict: { type: "noul", noul: 0.9 } }), /did not return a choice/);
	assert.throws(() => judge(noulPack, item, { a: { type: "choice", choice: "x", confidence: 1, probabilities: {} }, b: { type: "noul", noul: 1 } }), /did not return a noul/);
});
