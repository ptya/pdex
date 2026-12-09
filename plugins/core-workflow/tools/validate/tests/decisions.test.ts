/** The plan document's decision log, read once: what becomes an item and what code settles. */
import { test } from "node:test";
import assert from "node:assert/strict";
import { mkdtempSync, readFileSync, writeFileSync } from "node:fs";
import { join } from "node:path";
import { tmpdir } from "node:os";
import { SECTIONS, extractConflicts, extractGaps, extractProvenance, pairCount, parsePlan } from "../extract/decisions.ts";

const FIXTURE = join(import.meta.dirname, "fixtures", "plan-recurrence.md");
const PLAN_SKILL = join(import.meta.dirname, "..", "..", "..", "skills", "plan", "SKILL.md");
const write = (body: string) => {
	const p = join(mkdtempSync(join(tmpdir(), "decisions-")), "plan.md");
	writeFileSync(p, body);
	return p;
};

test("the fixture parses into the ids the tables name", () => {
	const plan = parsePlan(FIXTURE);
	assert.deepEqual([...plan.answers.keys()], ["A1", "A2", "A3", "A4", "A5", "A6", "A7"]);
	assert.deepEqual(plan.decisions.map((d) => d.id), ["D1", "D2", "D3", "D4", "D5", "D6", "D7", "D8", "D9"]);
	assert.deepEqual(plan.candidates.map((g) => g.id), ["G1", "G2", "G3"]);
	assert.ok(!plan.decisions.some((d) => d.id.startsWith("O")), "an On is open, never a decision to judge");
});

test("each decision's from list is the answers it names, in order", () => {
	const by = new Map(parsePlan(FIXTURE).decisions.map((d) => [d.id, d.from]));
	assert.deepEqual(by.get("D1"), ["A1"]);
	assert.deepEqual(by.get("D4"), ["A3", "A4"]);
	assert.deepEqual(by.get("D8"), ["A6", "A7"]);
	assert.deepEqual(by.get("D9"), []);
});

test("an answer is kept verbatim, and a wrapped bullet joins into one line", () => {
	const plan = parsePlan(FIXTURE);
	assert.equal(plan.answers.get("A2")!.text, "clamp style -> 31st always, unless the month has less, then the last day.");
	assert.equal(plan.answers.get("A1")!.question, "Does a recurrence have an end date?");
	const d2 = plan.decisions.find((d) => d.id === "D2")!;
	assert.ok(!d2.text.includes("\n"));
	assert.match(d2.text, /has one and on the last day/);
});

test("goal is the section's text and non-goals are its bullets", () => {
	const plan = parsePlan(FIXTURE);
	assert.match(plan.goal, /^Set up a transaction once/);
	assert.ok(!plan.goal.includes("\n"));
	assert.deepEqual(plan.nonGoals, ["Emails or push alerts when something is due", "Projected future balances"]);
});

test("a decision with no from is decided without the model: cites no owner answer", () => {
	const d9 = extractProvenance(FIXTURE).find((i) => i.id === "D9")!;
	assert.equal(d9.decided?.outcome, "fail");
	assert.equal(d9.decided?.detail, "cites no owner answer");
	assert.equal(d9.state, null);
});

test("a decision citing an answer the record does not have is decided too, naming the id", () => {
	const p = write(["## Interview record", "- A1 — Q: q?", "  A: yes", "## Decision log", "- **D1** (from A1, A9): x."].join("\n"));
	const [d1] = extractProvenance(p);
	assert.equal(d1!.decided?.outcome, "fail");
	assert.match(d1!.decided!.detail, /A9/);
});

test("a provenance item carries only its decision and the answers it cites", () => {
	const d4 = extractProvenance(FIXTURE).find((i) => i.id === "D4")!;
	const state = d4.state as { decision: string; owner_answers: { question: string; answer: string }[] };
	assert.deepEqual(Object.keys(state), ["decision", "owner_answers"]);
	assert.equal(state.owner_answers.length, 2);
	assert.match(state.owner_answers[0]!.answer, /^yes, a transaction dated in the future/);
	assert.match(state.owner_answers[0]!.question, /future be approved\?$/, "an answer travels with the question that drew it: 'no' alone means nothing");
	assert.ok(!state.owner_answers.some((a) => /clamp/.test(a.answer)), "an answer the decision does not cite is not sent");
	assert.match(d4.where, /plan-recurrence\.md:\d+$/);
});

test("conflicts is every unordered pair, and the count is n(n-1)/2", () => {
	const items = extractConflicts(FIXTURE);
	assert.equal(items.length, pairCount(9));
	assert.equal(items.length, 36);
	assert.equal(items[0]!.id, "D1+D2");
	assert.equal(items[items.length - 1]!.id, "D8+D9");
	assert.deepEqual(Object.keys(items[0]!.state as object), ["a", "b"]);
	const ids = new Set(items.map((i) => i.id));
	assert.ok(![...ids].some((id) => ids.has(id.split("+").reverse().join("+"))), "no pair appears in both orders");
	assert.equal(pairCount(1), 0);
	assert.equal(pairCount(41), 820);
});

test("a gaps item carries the candidate, the goal, the non-goals and every decision", () => {
	const items = extractGaps(FIXTURE);
	assert.deepEqual(items.map((i) => i.id), ["G1", "G2", "G3"]);
	const state = items[0]!.state as { candidate: string; goal: string; non_goals: string[]; decisions: string[] };
	assert.deepEqual(Object.keys(state), ["candidate", "goal", "non_goals", "decisions"]);
	assert.equal(state.decisions.length, 9);
	assert.equal(state.non_goals.length, 2);
	assert.match(state.candidate, /29 February/);
});

test("candidates with no goal section is an input the tool refuses, not an empty goal sent to the model", () => {
	const p = write(["## Gap candidates", "- G1: anything?"].join("\n"));
	assert.throws(() => extractGaps(p), /## Goal/);
});

test("a document without the sections is nothing to check, not an error", () => {
	const p = write("# Plan\n\nProse only.\n");
	assert.equal(extractProvenance(p).length, 0);
	assert.equal(extractConflicts(p).length, 0);
	assert.equal(extractGaps(p).length, 0);
});

test("an image answer is kept as written, marker included", () => {
	const p = write(["## Interview record", "- A1 — Q: Which layout?", "  A: [image] a two-column register with the schedule on the right"].join("\n"));
	assert.match(parsePlan(p).answers.get("A1")!.text, /^\[image\] a two-column/);
});

test("a heading that appears twice, as an additive merge leaves it, is read in full", () => {
	const p = write([
		"## Decision log", "- **D1** (from A1): first.",
		"## Notes", "prose",
		"## Decision log", "- **D2** (from A1): second.",
		"## Goal", "one", "## Goal", "two",
	].join("\n"));
	const plan = parsePlan(p);
	assert.deepEqual(plan.decisions.map((d) => d.id), ["D1", "D2"]);
	assert.equal(plan.goal, "one two");
});

test("an id used twice is refused, naming the id and the section, never silently overwritten", () => {
	const p = write(["## Interview record", "- A1 — Q: q?", "  A: first", "- A1 — Q: q?", "  A: second"].join("\n"));
	assert.throws(() => parsePlan(p), /A1 appears twice in Interview record/);
	const d = write(["## Decision log", "- **D2** (from A1): x.", "- **D2** (from A1): y."].join("\n"));
	assert.throws(() => parsePlan(d), /D2 appears twice in Decision log/);
});

test("an unreadable document is reported as unreadable", () => {
	assert.throws(() => parsePlan("/nope/plan.md"), /cannot read/);
});

test("plan's Output section and its stories reference write every heading the extractor reads, by that exact name", () => {
	const skill = readFileSync(PLAN_SKILL, "utf8");
	const stories = readFileSync(join(PLAN_SKILL, "..", "references", "story-interview.md"), "utf8");
	for (const heading of Object.values(SECTIONS)) {
		assert.ok(skill.includes(`\`## ${heading}\``), `plan/SKILL.md does not name the \`## ${heading}\` section the extractor parses`);
		assert.ok(stories.includes(`\`## ${heading}\``), `story-interview.md does not name the \`## ${heading}\` section the stories document must carry`);
	}
});

test("a record nested under the story it belongs to is read, and ends where that story ends", () => {
	const p = write([
		"# Stories",
		"## Story 7: Importing",
		"1. One checkbox next to the Import button.",
		"### Record",
		"#### Goal",
		"An import arrives approved unless the person opts out.",
		"#### Interview record",
		"- A1 — Q: Should both imports show the checkbox?",
		"  A: yes, both",
		"#### Decision log",
		"- **D1** (from A1): Both imports show the checkbox.",
		"#### Gap candidates",
		"- G1: Does the checkbox remember its last state?",
		"## Story 8: Later",
		"- **D9** (from A1): not part of any decision log.",
	].join("\n"));
	const plan = parsePlan(p);
	assert.deepEqual([...plan.answers.keys()], ["A1"]);
	assert.deepEqual(plan.decisions.map((d) => d.id), ["D1"]);
	assert.deepEqual(plan.candidates.map((g) => g.id), ["G1"]);
	assert.match(plan.goal, /^An import arrives approved/);
	assert.equal(extractProvenance(p).length, 1);
});

test("a sub-heading inside a record section does not cut the section short", () => {
	const p = write(["## Decision log", "### Imports", "- **D1** (from A1): x.", "### Repeats", "- **D2** (from A1): y."].join("\n"));
	assert.deepEqual(parsePlan(p).decisions.map((d) => d.id), ["D1", "D2"]);
});

test("a heading inside a fenced example is not a record section", () => {
	const plan = parsePlan(write([
		"## Decision log", "- **D1** (from A1): the real one.", "",
		"## Notes", "```", "### Decision log", "- **D2** (from A1): an example only.", "```",
	].join("\n")));
	assert.deepEqual(plan.decisions.map((d) => d.id), ["D1"]);
});

test("a task's own Goal and Non-goals do not join the document's", () => {
	const plan = parsePlan(write([
		"## Goal", "Ship the export.", "## Non-goals", "- No import.",
		"## Tasks", "### C-1: One", "#### Goal", "Pick a format.", "#### Non-goals", "- No PDF.",
	].join("\n")));
	assert.equal(plan.goal, "Ship the export.");
	assert.deepEqual(plan.nonGoals, ["No import."]);
});
