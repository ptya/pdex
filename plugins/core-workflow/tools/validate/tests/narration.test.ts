/**
 * The narration pack: does a sentence of a runtime prompt instruct or explain.
 *
 * Calibration against tests/fixtures/prompt-sample.md, jev-1.13.0, three runs after the final
 * wording (choice, confidence, P(explains)). Floor 0.5.
 *
 *   sentence                                                   label      run 1      run 2         run 3
 *   Confirm TYPESAFE_API_KEY is set.                           instructs  ins        ins 1.00 .00  ins 1.00 .00
 *   Every one of these was a real bug found by …               explains   exp 1.00   exp 0.99 1.0  exp 0.99 1.0
 *   Never resolve a real design decision by assumption.        instructs  ins        ins 1.00 .00  ins 1.00 .00
 *   Run --help first, never read the script's source …         instructs  ins        ins 1.00 .00  ins 1.00 .00
 *   This isn't a style preference; it's the fix for …          explains   exp 1.00   exp 1.00 1.0  exp 1.00 1.0
 *   Prose reviewed as prose never converges.                   explains   exp 0.83   exp 0.66 .83  exp 0.67 .83
 *   Report the counts it printed and the count you corrected.  instructs  ins        ins 1.00 .00  ins 1.00 .00
 *
 * Added with the list-intro and abbreviation handling, two runs (choice, confidence, P(explains);
 * the report hides the split under the floor):
 *
 *   Stop when any of these holds:                              instructs  ins 1.00 .00   ins 1.00 .00
 *   A phase boundary is reached.            (+ list_intro)     instructs  ins 0.98 .01   ins 0.99 .01
 *   Remaining questions are blocked on the user.  (+ intro)    instructs  ins 0.84 .08   ins 0.88 .06
 *   The scope limit is hit (e.g. "one task only"), so the …    instructs  ins 0.12 —     ins 0.04 —
 *
 * Eleven of the fixture's sentences reach the model; the fence, the table row, the indented banner,
 * the comment and the two-word fragment do not. Without `list_intro`, the same two items read as
 * instructs at 0.04 confidence over `iterate`'s stopping rule; with it, 0.98 and 0.84. The
 * abbreviation sentence is synthetic and lands under the floor, which is DECIDE, not a defect. A
 * sentence carrying an instruction and its reason ("…has no offline mode, so stop here…") reads as
 * instructs at 0.98: removing it would change what the agent does, which is the boundary.
 */
import { test } from "node:test";
import assert from "node:assert/strict";
import { execFileSync } from "node:child_process";
import { tmpdir } from "node:os";
import { join } from "node:path";
import { loadPack } from "../cli.ts";
import { runPack } from "../jev.ts";
import { extractSentences } from "../extract/sentences.ts";
import { EXIT } from "../types.ts";

const CLI = join(import.meta.dirname, "..", "cli.ts");
const FIXTURE = join(import.meta.dirname, "fixtures", "prompt-sample.md");
const pack = loadPack("narration");

const EXPLAINS = [/real bug/, /style preference/, /never converges/];
/** Run B above: the split-confidence rows, everything else at 1. */
const answerFor = (sentence: string) => {
	const kind = EXPLAINS.some((re) => re.test(sentence)) ? "explains" : "instructs";
	const confidence = /never converges/.test(sentence) ? 0.66 : /blocked on the user/.test(sentence) ? 0.88 : /scope limit/.test(sentence) ? 0.04 : 1;
	const probabilities = { instructs: 0, explains: 0, [kind]: 1 };
	return new Response(
		JSON.stringify({ model: pack.model, answers: { kind: { type: "choice", choice: kind, confidence, probabilities } }, usage: { input_tokens: 1, output_tokens: 1 } }),
		{ status: 200, headers: { "content-type": "application/json" } },
	);
};

function run(args: string[]): { code: number; out: string; err: string } {
	const env: NodeJS.ProcessEnv = { ...process.env, XDG_CACHE_HOME: join(tmpdir(), `validate-test-cache-${process.pid}`) };
	delete env.TYPESAFE_API_KEY;
	delete env.PERPLEXITY_API_KEY;
	delete env.CORE_WORKFLOW_CLASSIFIER;
	try {
		return { code: 0, out: execFileSync(process.execPath, [CLI, ...args], { encoding: "utf8", env, stdio: ["ignore", "pipe", "pipe"] }), err: "" };
	} catch (e) {
		const x = e as { status: number; stdout: string; stderr: string };
		return { code: x.status, out: x.stdout ?? "", err: x.stderr ?? "" };
	}
}

test("the pack is one Choice, instructs or explains, and an explanation is the row to act on", () => {
	assert.equal(pack.verdict.kind, "choice");
	if (pack.verdict.kind !== "choice") return;
	assert.deepEqual(Object.keys((pack.questions["kind"] as { criteria: object }).criteria).sort(), ["explains", "instructs"]);
	assert.deepEqual(pack.verdict.map, { instructs: "pass", explains: "fail" });
	assert.equal(pack.verdict.belowConfidence, "review");
	assert.equal((pack as { soft?: boolean }).soft, undefined);
});

test("prose sentences reach the model; frontmatter, headings, fences, tables, indented blocks, comments and fragments do not", () => {
	const items = extractSentences(FIXTURE);
	const texts = items.map((i) => (i.state as { sentence: string }).sentence);
	assert.equal(items.length, 11, texts.join("\n"));
	assert.equal(texts[0], "Confirm TYPESAFE_API_KEY is set.");
	assert.equal(texts[1], "Every one of these was a real bug found by adversarial review.");
	assert.match(texts[3]!, /^Run `--help` first/);
	assert.match(texts[4]!, /^This isn't a style preference/, "a wrapped bullet's second sentence is one sentence");
	assert.equal(texts[6], "Report the counts it printed and the count you corrected.");
	for (const t of texts) {
		assert.ok(!/inside a fence|table row|banner|comment line|^Stop\.$|^name:|description:/.test(t), `should have been skipped: ${t}`);
	}
	assert.match(items[0]!.where, /prompt-sample\.md:10$/);
	assert.match(items[5]!.where, /prompt-sample\.md:16$/);
	for (const i of items.slice(0, 8)) assert.deepEqual(Object.keys(i.state as object), ["sentence"]);
});

test("a list item carries the sentence that introduces its list; the intro itself and a plain paragraph do not", () => {
	const items = extractSentences(FIXTURE);
	const intro = items.find((i) => i.claim === "Stop when any of these holds:")!;
	assert.deepEqual(Object.keys(intro.state as object), ["sentence"]);
	for (const claim of ["A phase boundary is reached.", "Remaining questions are blocked on the user."]) {
		const item = items.find((i) => i.claim === claim)!;
		assert.deepEqual(item.state, { sentence: claim, list_intro: "Stop when any of these holds:" });
	}
	const after = items.find((i) => /scope limit/.test(i.claim))!;
	assert.deepEqual(Object.keys(after.state as object), ["sentence"], "a paragraph after the list is not an item of it");
	const early = items.find((i) => i.claim === "Never resolve a real design decision by assumption.")!;
	assert.deepEqual(Object.keys(early.state as object), ["sentence"], "a list under a paragraph that does not end in a colon has no intro");
});

test("an abbreviation does not end a sentence", () => {
	const items = extractSentences(FIXTURE);
	assert.equal(items.filter((i) => /scope limit|one task only/.test(i.claim)).length, 1);
	assert.equal(items.find((i) => /scope limit/.test(i.claim))!.claim, 'The scope limit is hit (e.g. "one task only"), so the run ends.');
});

test("the fixture's live labels take the table's outcomes", async () => {
	const judged = await runPack(pack, extractSentences(FIXTURE), {
		apiKey: "k",
		fetch: async (_url, init) => {
			const { state } = JSON.parse(String((init as { body: string }).body)) as { state: { sentence: string } };
			return answerFor(state.sentence);
		},
	});
	assert.equal(judged.filter((j) => j.outcome === "fail").length, 3);
	assert.equal(judged.filter((j) => j.outcome === "pass").length, 7);
	assert.equal(judged.filter((j) => j.outcome === "review").length, 1);
	assert.equal(judged.find((j) => /never converges/.test(j.claim))!.outcome, "fail", "0.66 clears the 0.5 floor");
	assert.equal(judged.find((j) => /scope limit/.test(j.claim))!.outcome, "review", "0.04 is handed back");
	for (const j of judged) assert.ok(j.label === "instructs" || j.label === "explains");
});

test("an unreadable document is reported as unreadable", () => {
	assert.throws(() => extractSentences("/nope/SKILL.md"), /cannot read/);
});

test("--help documents narration as a <md> validator over a skill's sentences", () => {
	const r = run(["--help"]);
	assert.equal(r.code, EXIT.clean);
	assert.match(r.out, /narration {2}<md>/);
	assert.match(r.out, /each sentence of a skill's prose/);
});

test("the fixture reaches the key check with no key and prints no verdict", () => {
	const r = run(["narration", FIXTURE]);
	assert.equal(r.code, EXIT.handedOver, r.err);
	assert.match(r.out, /^HANDED OVER: \d+ items for an agent to answer are in \S+; write the answers to \S+ and run the same command again with --answers \S+\n$/);
	assert.ok(!/instructs|explains|FIX/.test(r.out.replace(/^HANDED OVER.*/, "")));
});
