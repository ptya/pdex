/**
 * What a run shows when it needed a classifier and none answered: the hand-over line alone, and
 * nothing else. Every run goes through run-cli.ts, so the fetch stub answers in place of the
 * service and counts the requests. no-classifier-runs.json holds the outputs of runs that need no
 * hand-over, which this must leave alone.
 */
import { test } from "node:test";
import assert from "node:assert/strict";
import { mkdtempSync, readFileSync, realpathSync, writeFileSync } from "node:fs";
import { join } from "node:path";
import { tmpdir } from "node:os";
import { runCli } from "./fixtures/run-cli.ts";
import { RECORDED_CASES, runCase, type NoClassifierCase } from "./fixtures/no-classifier-cases.ts";
import { loadPack } from "../cli.ts";
import { cacheKey, writeCached } from "../cache.ts";
import { selectAdapter } from "../classifier.ts";
import { extractCitations } from "../extract/citations.ts";
import { EXIT } from "../types.ts";

type Recorded = { code: number; out: string; err: string; requests: string[]; cache: Record<string, string>; outFile: string | null };
const RECORDED = JSON.parse(readFileSync(join(import.meta.dirname, "fixtures", "no-classifier-runs.json"), "utf8")) as Record<string, Recorded>;

const KEY = { TYPESAFE_API_KEY: "k" };
const NONE = '{ "classifier": "none" }\n';
const line = (n: number) => new RegExp(`^HANDED OVER: ${n} items for an agent to answer are in \\S+; write the answers to \\S+ and run the same command again with --answers \\S+\\n$`);

const run = (c: Omit<NoClassifierCase, "name">) => runCase({ name: "", ...c });

test("the recorded cases are the ones no-classifier-runs.json holds", () => {
	assert.deepEqual(Object.keys(RECORDED).sort(), RECORDED_CASES.map((c) => c.name).sort());
});

for (const [what, env, config] of [
	["no key", {}, undefined],
	["a config set to none", KEY, NONE],
] as const)
	for (const extra of [[], ["--soft"], ["--json"], ["--soft", "--json"]]) {
		const json = extra.includes("--json");
		test(`${what} ${extra.join(" ")}: the line alone ${json ? "on stderr" : "on stdout"}, exit 9, no --out, nothing sent`, () => {
			const r = run({ args: ["citations", "doc.md", ...extra, "--out", "out.json"], env, ...(config ? { config } : {}) });
			assert.equal(r.code, EXIT.handedOver, r.err);
			assert.match(json ? r.err : r.out, line(1 + 4), "the unasked citation and the four controls; code settles the missing line");
			assert.equal(json ? r.out : r.err, "");
			assert.equal(r.outFile, null);
			assert.deepEqual(r.requests, []);
			assert.deepEqual(r.cache, {});
		});
	}

test("a control kept from an earlier run that misses: the run still hands over what the cache lacks", () => {
	for (const extra of [[], ["--soft"]]) {
		// The fake's answers are kept under the pack's model, which typesafe asks.
		const r = run({ args: ["citations", "doc2.md", ...extra, "--out", "out.json"], env: { CORE_WORKFLOW_CLASSIFIER: "typesafe" }, warm: ["citations", "doc.md"] });
		assert.equal(r.code, EXIT.handedOver, r.err);
		assert.match(r.out, line(1));
		assert.equal(r.outFile, null);
		assert.deepEqual(r.requests, []);
	}
});

test("nothing settled by code: the line alone, exit 9, with or without --soft or a config set to none", () => {
	for (const [env, config] of [[{}, undefined], [KEY, NONE]] as const)
		for (const extra of [[], ["--soft"]]) {
			const r = run({ args: ["ownership", "choices.json", ...extra, "--out", "out.json"], env, ...(config ? { config } : {}) });
			assert.equal(r.code, EXIT.handedOver, r.err);
			assert.match(r.out, /^HANDED OVER: \d+ items /);
			assert.equal(r.out.split("\n").filter(Boolean).length, 1);
			assert.equal(r.err, "");
			assert.equal(r.outFile, null);
			assert.deepEqual(r.requests, []);
		}
});

test("every item and control answered from the cache: no line, the run's normal report and exit, as recorded", () => {
	for (const name of ["all settled, no key", "all settled, soft"]) {
		const r = runCase(RECORDED_CASES.find((c) => c.name === name)!);
		assert.doesNotMatch(r.out + r.err, /HANDED OVER/);
		assert.deepEqual(r, RECORDED[name], name);
	}
});

test("runs a classifier answers equal their recorded output", () => {
	for (const c of RECORDED_CASES.filter((c) => c.name.startsWith("fake") || c.name.startsWith("key"))) {
		const r = runCase(c);
		assert.notEqual(r.code, EXIT.handedOver, c.name);
		assert.deepEqual(r, RECORDED[c.name], c.name);
	}
});

test("one item kept and one not: only the other one and the controls are handed over", async () => {
	const dir = realpathSync(mkdtempSync(join(tmpdir(), "no-classifier-")));
	const root = join(import.meta.dirname, "fixtures", "proj");
	const doc = join(dir, "d.md");
	writeFileSync(doc, "Summed at `src/app.ts:2`, and `src/app.ts:3`.\n");
	const pack = loadPack("citations");
	const v = pack.verdict;
	if (v.kind !== "choice") throw new Error("citations is a choice pack");
	const passing = Object.keys(v.map).find((k) => v.map[k] === "pass")!;
	const cache = mkdtempSync(join(tmpdir(), "validate-cache-"));
	const model = (await selectAdapter(root)).model ?? pack.model;
	writeCached(join(cache, "core-workflow", "validate"), pack, cacheKey(pack, extractCitations(doc, root)[0]!.state, model), {
		[v.question]: { type: "choice", choice: passing, confidence: 0.99, probabilities: { [passing]: 0.99 } },
	});
	const r = runCli(["citations", doc, "--root", root], { cwd: dir, cache });
	assert.equal(r.code, EXIT.handedOver, r.err);
	assert.deepEqual(r.requests, []);
	assert.match(r.out, line(1 + 4));
});

test("a run with a header hands over without printing it", () => {
	const dir = realpathSync(mkdtempSync(join(tmpdir(), "no-classifier-")));
	const decisions = (n: number) =>
		["## Interview record", "- A1 — Q: q?", "  A: yes", "## Decision log", ...Array.from({ length: n }, (_, i) => `- **D${i + 1}** (from A1): decision number ${i + 1}.`), ""].join("\n");
	const cache = mkdtempSync(join(tmpdir(), "validate-cache-"));
	writeFileSync(join(dir, "plan.md"), decisions(2));
	runCli(["conflicts", "plan.md"], { cwd: dir, cache, env: { PERPLEXITY_API_KEY: "k" } });
	writeFileSync(join(dir, "plan.md"), decisions(3));
	const r = runCli(["conflicts", "plan.md"], { cwd: dir, cache });
	assert.equal(r.code, EXIT.handedOver, r.err);
	assert.deepEqual(r.requests, []);
	assert.match(r.out, line(2), "D1+D3 and D2+D3; D1+D2 and the controls are kept");
});
