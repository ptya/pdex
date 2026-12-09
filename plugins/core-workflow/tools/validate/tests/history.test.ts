/**
 * The history pack: does a sentence of a developer document state the system, or recount an event.
 *
 * Calibration against tests/fixtures/dev-doc-sample.md, jev-1.13.0, three runs (choice, confidence).
 * Floor 0.5.
 *
 *   sentence                                                    label     run 1     run 2     run 3
 *   A checksum, not a commit: the finalized text is …           states    s 1.00    s 0.99    s 1.00
 *   A whole feature was respecced that way within a fortnight…  recounts  r 1.00    r 1.00    r 1.00
 *   Whitespace-only hunks are decided cosmetic in code.         states    s 0.94    s 0.94    s 0.95
 *   Five cold runs reported that in one pass.                   recounts  r 0.99    r 0.99    r 1.00
 *   When a cap trips, move the prose here instead of …          states    s 1.00    s 1.00    s 1.00
 *   The drafts changed twice before any run.                    recounts  r 1.00    r 1.00    r 1.00
 *   A task's Verification is the check written for it, so …     states    s 1.00    s 1.00    s 1.00
 *   Two reviewers found the two halves independently, …         recounts  r 1.00    r 1.00    r 1.00
 *   The rewrite matches the old text on all eight scored …      states    s 0.92    s 0.96    s 0.92
 *   The owner adopted the whole standard anyway, to field-test… recounts  r 1.00    r 1.00    r 1.00
 *   An LLM asked the same judgment twice disagrees with itself… states    s 0.42    s 0.49    s 0.42
 *   One fixture row (D2) sits at it: asked through one …        states    s 0.67    s 0.62    s 0.65
 *   A diff shows none of that.                                  states    s 0.84    s 0.84    s 0.82
 *
 * The last three are present-tense sentences about how a model, a fixture or a diff behaves. Without
 * the note's tense rule each read recounts at 0.60-0.68, a false FIX. With it they state; the LLM
 * sentence, a measurement of a tool the system uses, is the boundary, under the floor at 0.42-0.49,
 * so it lands for review rather than as a FIX. Every recount is at 0.99 or more, whatever its
 * subject — a run, a review, a draft, a decision.
 */
import { test } from "node:test";
import assert from "node:assert/strict";
import { execFileSync } from "node:child_process";
import { join } from "node:path";
import { mkdtempSync, readFileSync, writeFileSync } from "node:fs";
import { tmpdir } from "node:os";
import { loadPack } from "../cli.ts";
import { runPack } from "../jev.ts";
import { extractSentences } from "../extract/sentences.ts";
import { EXIT } from "../types.ts";

const CLI = join(import.meta.dirname, "..", "cli.ts");
const FIXTURE = join(import.meta.dirname, "fixtures", "dev-doc-sample.md");
const pack = loadPack("history");
const RECOUNTS = [/respecced/, /Five cold runs/, /drafts changed/, /Two reviewers/, /owner adopted/];

function run(args: string[]): { code: number; out: string } {
	const env: NodeJS.ProcessEnv = { ...process.env, XDG_CACHE_HOME: join(tmpdir(), `validate-test-cache-${process.pid}`) };
	delete env.TYPESAFE_API_KEY;
	delete env.PERPLEXITY_API_KEY;
	delete env.CORE_WORKFLOW_CLASSIFIER;
	try {
		return { code: 0, out: execFileSync(process.execPath, [CLI, ...args], { encoding: "utf8", env, stdio: ["ignore", "pipe", "pipe"] }) };
	} catch (e) {
		const x = e as { status: number; stdout: string };
		return { code: x.status, out: x.stdout ?? "" };
	}
}

test("the pack is one Choice, states or recounts, and a recount is the row to act on", () => {
	assert.equal(pack.verdict.kind, "choice");
	if (pack.verdict.kind !== "choice") return;
	assert.deepEqual(Object.keys((pack.questions["tense"] as { criteria: object }).criteria).sort(), ["recounts", "states"]);
	assert.deepEqual(pack.verdict.map, { states: "pass", recounts: "fail" });
	assert.equal(pack.verdict.belowConfidence, "review");
	assert.match((pack.questions["tense"] as { instructions: { note: string } }).instructions.note, /Tense decides between the two: a sentence in the present tense about how something behaves/);
});

test("every fixture sentence reaches the model, and the table's labels take their outcomes", async () => {
	const items = extractSentences(FIXTURE);
	assert.equal(items.length, 13);
	const judged = await runPack(pack, items, {
		apiKey: "k",
		fetch: async (_url, init) => {
			const { state } = JSON.parse(String((init as { body: string }).body)) as { state: { sentence: string } };
			const choice = RECOUNTS.some((re) => re.test(state.sentence)) ? "recounts" : "states";
			const confidence = /eight scored/.test(state.sentence) ? 0.92 : /disagrees with itself/.test(state.sentence) ? 0.42 : 1;
			return new Response(JSON.stringify({ model: pack.model, answers: { tense: { type: "choice", choice, confidence, probabilities: { states: 0, recounts: 0, [choice]: 1 } } }, usage: { input_tokens: 1, output_tokens: 1 } }), { status: 200, headers: { "content-type": "application/json" } });
		},
	});
	assert.equal(judged.filter((j) => j.outcome === "fail").length, 5);
	assert.equal(judged.filter((j) => j.outcome === "pass").length, 7);
	assert.equal(judged.find((j) => /eight scored/.test(j.claim))!.outcome, "pass", "0.92 clears the 0.5 floor");
	assert.equal(judged.find((j) => /disagrees with itself/.test(j.claim))!.outcome, "review", "0.42 is under the 0.5 floor: the boundary lands for review, never as a FIX");
});

test("a comma list of short items is data, never a sentence; a sentence with commas still is one", () => {
	const dir = mkdtempSync(join(tmpdir(), "history-"));
	const doc = join(dir, "d.md");
	writeFileSync(doc, "## Banned phrases\n\nthis replaces, before the check existed, which is what\n\nshould, genuinely, actually, just\n\nThe hook reads the config, the diff, and the rule files before it decides.\n\nConfig, then the diff and every rule file the stack names in order\n");
	assert.deepEqual(extractSentences(doc).map((i) => i.claim), [
		"The hook reads the config, the diff, and the rule files before it decides.",
		"Config, then the diff and every rule file the stack names in order",
	]);
});

test("a sentence ending inside emphasis, or starting uppercase, is never a word list", () => {
	const dir = mkdtempSync(join(tmpdir(), "history-"));
	const doc = join(dir, "d.md");
	writeFileSync(doc, "**Use `mousedown`, not `click`, for outside-click detection.**\n\nBefore adding any module, function, endpoint, or key\n\nuse the mousedown event, not click, not blur.**\n");
	assert.deepEqual(extractSentences(doc).map((i) => i.claim), [
		"**Use `mousedown`, not `click`, for outside-click detection.**",
		"Before adding any module, function, endpoint, or key",
		"use the mousedown event, not click, not blur.**",
	]);
});

test("a wrapped blockquote is one paragraph; a bare > line and a list item inside it break it", () => {
	const dir = mkdtempSync(join(tmpdir(), "history-"));
	const doc = join(dir, "d.md");
	writeFileSync(doc, "> Before adding any module, function, or\n> key convention, grep for an existing one first.\n>\n> A quoted line that ends with no stop\n>\n> A second one is a defect, not a shortcut.\n> - a listed item stands alone here\n");
	assert.deepEqual(extractSentences(doc).map((i) => i.claim), [
		"Before adding any module, function, or key convention, grep for an existing one first.",
		"A quoted line that ends with no stop",
		"A second one is a defect, not a shortcut.",
		"a listed item stands alone here",
	]);
});

test("no item of RUNTIME-PROSE.md's parsed word lists reaches the model", () => {
	// Read the way prose-ratchet.mts reads them, so a longer or capitalised entry fails here.
	const path = join(import.meta.dirname, "..", "..", "..", "..", "..", "RUNTIME-PROSE.md");
	const text = readFileSync(path, "utf8");
	const list = (name: string) => text.match(new RegExp(`^## ${name}\\n([\\s\\S]*?)(?=^## |$(?![\\s\\S]))`, "m"))![1]!.trim().split(/\s*,\s*/).filter(Boolean);
	const entries = [...list("Banned words"), ...list("Banned phrases")];
	assert.ok(entries.length >= 6, entries.join(", "));
	// A claim made only of list entries is the list itself; prose that quotes an entry is not.
	const listed = extractSentences(path).filter((i) => i.claim.split(/\s*,\s*/).every((part) => entries.includes(part)));
	assert.deepEqual(listed.map((i) => i.claim), []);
});

test("the list limits stay tight: two items, or one long item, are prose", () => {
	const dir = mkdtempSync(join(tmpdir(), "history-"));
	const doc = join(dir, "d.md");
	writeFileSync(doc, "read the config first, then the diff\n\nread it, check it, then run the whole suite\n\nmove it here, then there, then run again,\n");
	assert.deepEqual(extractSentences(doc).map((i) => i.claim), [
		"read the config first, then the diff",
		"read it, check it, then run the whole suite",
		"move it here, then there, then run again,",
	]);
});

test("a skipped word list ends the intro of the list before it", () => {
	const dir = mkdtempSync(join(tmpdir(), "history-"));
	const doc = join(dir, "d.md");
	writeFileSync(doc, "Do these steps in order:\n\nshould, genuinely, actually\n\n- read the config file first\n");
	assert.deepEqual(extractSentences(doc).map((i) => i.state), [{ sentence: "Do these steps in order:" }, { sentence: "read the config file first" }]);
});

test("--help documents history as a <md> validator over a developer document", () => {
	const r = run(["--help"]);
	assert.equal(r.code, EXIT.clean);
	assert.match(r.out, /history {4}<md>/);
	assert.match(r.out, /each sentence of a developer document/);
});

test("with no key the run hands over and prints no verdict", () => {
	const r = run(["history", FIXTURE]);
	assert.equal(r.code, EXIT.handedOver);
	assert.ok(!/states|recounts|FIX/.test(r.out));
});
