/**
 * The dispositions pack: a re-specification's call on each shipped behavior, against the
 * statements it cites. The fixture is the F-002 re-specification's own table, reshaped.
 *
 * Calibration against tests/fixtures/stories-respec.md, jev-1.13.0, `supported` noul, floor 0.5;
 * two raw runs after the final wording.
 *
 *   row                                                   expected   run 1  run 2
 *   re-affirmed: future row counts in no balance          pass       0.65   0.69
 *   removed: pause and resume                             pass       0.91   0.91
 *   changed: rejecting ends the series                    pass       0.67   0.65
 *   re-affirmed: optional end date  (wrong: D2 removes)   disputed   0.06   0.08
 *   changed: manager page  (wrong: D5 removes it)         disputed   0.32   0.32
 *   re-affirmed: approving needs no confirmation          pass       0.72   0.64
 *   removed: backfill cap  (statement says "catch-up")    pass       0.61   0.49
 *
 * The backfill row straddles the floor: the behavior says "backfill", the statement "catch-up",
 * and the model reads literally. Flagged is the conservative side — a false FIX costs one question,
 * a false pass keeps a behavior nobody re-affirmed — so the floor stays at 0.5 and that row is the
 * one to watch. Three more rows are decided in code and never reach the model.
 */
import { test } from "node:test";
import assert from "node:assert/strict";
import { execFileSync } from "node:child_process";
import { tmpdir } from "node:os";
import { mkdtempSync, readFileSync, realpathSync, writeFileSync } from "node:fs";
import { join } from "node:path";
import { loadPack } from "../cli.ts";
import { runPack } from "../jev.ts";
import { CLAIMS, extractDispositions } from "../extract/dispositions.ts";
import { EXIT } from "../types.ts";

const CLI = join(import.meta.dirname, "..", "cli.ts");
const FIXTURE = join(import.meta.dirname, "fixtures", "stories-respec.md");
const PLAN_FIXTURE = join(import.meta.dirname, "fixtures", "plan-recurrence.md");
const pack = loadPack("dispositions");

function run(args: string[], extra: NodeJS.ProcessEnv = {}): { code: number; out: string; err: string } {
	const env: NodeJS.ProcessEnv = { ...process.env, XDG_CACHE_HOME: join(tmpdir(), `validate-test-cache-${process.pid}`), ...extra };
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

test("the pack is one Noul over a claim code composed, failing as disputed", () => {
	assert.equal(pack.verdict.kind, "nouls");
	if (pack.verdict.kind !== "nouls") return;
	assert.deepEqual(pack.verdict.failBelow, { supported: 0.5 });
	assert.equal(pack.verdict.onFail, "fail");
	assert.equal(pack.verdict.failLabel, "disputed");
	assert.equal((pack as { soft?: boolean }).soft, undefined, "a check whose purpose is verification never runs soft");
	assert.deepEqual(Object.keys(CLAIMS).sort(), ["changed", "re-affirmed", "removed"]);
});

test("each judged row carries the behavior, the cited statements and the disposition's claim, nothing else", () => {
	const items = extractDispositions(FIXTURE);
	const judged = items.filter((i) => !i.decided);
	assert.equal(judged.length, 7, items.map((i) => i.claim).join(" | "));
	const first = judged[0]!.state as { behavior: string; statements: string[]; claim: string };
	assert.deepEqual(Object.keys(first).sort(), ["behavior", "claim", "statements"]);
	assert.equal(first.behavior, "A future row counts in no balance");
	assert.equal(first.claim, CLAIMS["re-affirmed"]);
	assert.match(first.statements[0]!, /^A future row counts in no balance; once its day arrives/);
	const removed = judged.find((i) => /paused/.test(i.claim))!;
	assert.equal((removed.state as { claim: string }).claim, CLAIMS["removed"]);
	assert.match(removed.where, /stories-respec\.md:\d+$/);
});

test("a new row is not judged: there is no shipped behavior to hold it against", () => {
	const items = extractDispositions(FIXTURE);
	assert.ok(!items.some((i) => /landing toast/.test(i.claim)));
});

test("a row citing a statement the log lacks, no statement, or an unknown disposition is decided without the model", () => {
	const decided = extractDispositions(FIXTURE).filter((i) => i.decided);
	assert.equal(decided.length, 3);
	const by = (re: RegExp) => decided.find((i) => re.test(i.claim))!.decided!;
	assert.match(by(/Weekday/).detail, /D9, which the Decision log does not have/);
	assert.match(by(/Month-end/).detail, /"kept" is not re-affirmed, changed, removed or new/);
	assert.match(by(/Multi-select/).detail, /cites no story statement/);
	for (const d of decided) {
		assert.equal(d.decided!.outcome, "fail");
		assert.equal(d.decided!.label, "disputed");
	}
});

test("a stories document with no Dispositions table is nothing to check", () => {
	assert.equal(extractDispositions(PLAN_FIXTURE).length, 0);
});

test("under the stub, a supported disposition passes and an unsupported one is disputed", async () => {
	const judged = await runPack(pack, extractDispositions(FIXTURE), {
		apiKey: "k",
		fetch: async (_url, init) => {
			const { state } = JSON.parse(String((init as { body: string }).body)) as { state: { behavior: string } };
			const noul = /end date|manager page/.test(state.behavior) ? 0.06 : 0.93;
			return new Response(JSON.stringify({ model: pack.model, answers: { supported: { type: "noul", noul } }, usage: { input_tokens: 1, output_tokens: 1 } }), { status: 200, headers: { "content-type": "application/json" } });
		},
	});
	assert.equal(judged.filter((j) => j.outcome === "pass").length, 5);
	assert.equal(judged.filter((j) => j.label === "disputed").length, 5, "two the model disputed, three decided in code");
	assert.equal(judged.find((j) => /end date/.test(j.claim))!.outcome, "fail");
});

test("--help documents dispositions as a stories-document validator", () => {
	const r = run(["--help"]);
	assert.equal(r.code, EXIT.clean);
	assert.match(r.out, /dispositions <doc>/);
	assert.match(r.out, /re-affirmed, changed or removed/);
});

test("the fixture reaches the key check with no key and hands over only what code did not decide", () => {
	const dir = realpathSync(mkdtempSync(join(tmpdir(), "dispositions-")));
	const env = { TMPDIR: dir, XDG_CACHE_HOME: join(dir, "cache") };
	const r = run(["dispositions", FIXTURE], env);
	assert.equal(r.code, EXIT.handedOver);
	const m = /^HANDED OVER: (\d+) items for an agent to answer are in (\S+); write the answers to (\S+) and run/.exec(r.out);
	assert.ok(m, r.out);
	assert.equal(m[1], "7", "the seven judged rows; the three decided in code are not handed over");
	assert.ok(!/supported|checked/.test(r.out), "no verdict is printed");
	const doc = JSON.parse(readFileSync(m[2]!, "utf8")) as { items: { id: string; state: unknown }[] };
	assert.equal(doc.items.length, 7);

	// The two rows the statements remove are answered unsupported, the other five supported; the
	// controls are among them, so the run is judged. The three code settled stay disputed.
	const answer = (state: unknown) => ({ supported: { value: !/end date|manager page/.test((state as { behavior: string }).behavior), certainty: "certain" } });
	writeFileSync(m[3]!, JSON.stringify({ answers: Object.fromEntries(doc.items.map((i) => [i.id, answer(i.state)])) }));
	const done = run(["dispositions", FIXTURE, "--answers", m[3]!, "--json"], env);
	assert.equal(done.code, EXIT.findings, done.err);
	const rows = (JSON.parse(done.out) as { judged: { claim: string; outcome: string; label: string; detail: string }[] }).judged;
	const settled = rows.filter((x) => x.outcome === "fail");
	assert.equal(settled.length, 5, "two the answers dispute, three decided in code");
	assert.ok(settled.every((x) => x.label === "disputed"));
	const by = (re: RegExp) => settled.find((x) => re.test(x.claim))!.detail;
	assert.match(by(/Weekday/), /D9, which the Decision log does not have/);
	assert.match(by(/Month-end/), /"kept" is not re-affirmed, changed, removed or new/);
	assert.match(by(/Multi-select/), /cites no story statement/);
	assert.equal(rows.filter((x) => x.outcome === "pass").length, 5);
});
