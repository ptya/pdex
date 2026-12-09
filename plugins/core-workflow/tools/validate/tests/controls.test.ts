/** Controls: known items judged with every run, whose miss withholds the run's verdicts. */
import { test } from "node:test";
import assert from "node:assert/strict";
import { mkdtempSync, realpathSync, writeFileSync } from "node:fs";
import { join } from "node:path";
import { tmpdir } from "node:os";
import { judgeWithControls, loadControls, report } from "../cli.ts";
import { runPack } from "../jev.ts";
import { cacheKey, writeCached } from "../cache.ts";
import { EXIT, ExitError, type Control, type Item, type Pack } from "../types.ts";

// These cases are typesafe's; the one about decider sets the variable itself.
process.env.CORE_WORKFLOW_CLASSIFIER = "typesafe";
// A config root outside any repository, so no project config overrides that variable.
const root = realpathSync(mkdtempSync(join(tmpdir(), "validate-root-")));

const pack: Pack = {
	id: "t", title: "T pack", model: "jev-1.13.0", minConfidence: 0.6,
	questions: { verdict: { type: "choice", instructions: "q", criteria: { good: "g", bad: "b" } } },
	verdict: { kind: "choice", question: "verdict", map: { good: "pass", bad: "fail" }, belowConfidence: "review" },
};
const items = (n: number): Item[] =>
	Array.from({ length: n }, (_, i) => ({ id: `i${i}`, where: `w${i}`, claim: `c${i}`, state: { i } }));

const answer = (choice: string) =>
	new Response(JSON.stringify({ model: "jev-1.13.0", answers: { verdict: { type: "choice", choice, confidence: 0.95, probabilities: { good: 0.95, bad: 0.05 } } }, usage: { input_tokens: 1, output_tokens: 1 } }), { status: 200, headers: { "content-type": "application/json" } });

/** Answers `bad` for a state carrying `bad: true`, `good` otherwise, and the reverse for a `c` in `flip`. */
function judge(flip: Set<string> = new Set()) {
	const seen = { calls: 0 };
	const fetch = async (_url: string, init?: RequestInit) => {
		seen.calls++;
		const state = (JSON.parse(String(init?.body)) as { state: { bad?: boolean; c?: string } }).state;
		const bad = state.bad === true;
		return answer(flip.has(state.c ?? "") ? (bad ? "good" : "bad") : bad ? "bad" : "good");
	};
	return { seen, fetch };
}

const controls: Control[] = [
	{ id: "ok", state: { c: "ok" }, expect: "pass" },
	{ id: "no", state: { c: "no", bad: true }, expect: "fail" },
];
const freshCache = () => mkdtempSync(join(tmpdir(), "validate-cache-"));

test("a control that hits leaves the verdicts and the exit code as they are, and the JSON counts it", async () => {
	const real = [...items(1), { id: "x", where: "wx", claim: "cx", state: { bad: true } }];
	const plain = await runPack(pack, real, { root, apiKey: "k", fetch: judge().fetch });
	const run = await judgeWithControls(pack, real, controls, { root, apiKey: "k", fetch: judge().fetch });
	assert.deepEqual(run.judged, plain);
	assert.deepEqual(run.controls, { checked: 2, missed: [] });
	const r = report(pack, run, { soft: false, reused: 0 });
	assert.equal(r.code, EXIT.findings);
	assert.doesNotMatch(r.text, /CONTROLS MISSED/);
	assert.match(r.text, /FIX[\s\S]*wx/);
	const json = JSON.parse(r.json) as { judged: { id: string }[]; controls: { checked: number } };
	assert.equal(json.controls.checked, 2);
	assert.deepEqual(json.judged.map((j) => j.id), ["i0", "x"], "a control is never one of the run's verdicts");
});

test("a control that misses withholds every verdict, names the miss and exits 7; the JSON keeps everything", async () => {
	const run = await judgeWithControls(pack, items(2), controls, { root, apiKey: "k", fetch: judge(new Set(["no"])).fetch });
	const r = report(pack, run, { soft: false, reused: 0 });
	assert.equal(r.code, EXIT.controlsMissed);
	assert.equal(EXIT.controlsMissed, 7);
	assert.match(r.text, /^T pack\nCONTROLS MISSED — the judge no longer answers the way this pack was calibrated; these verdicts are withheld\n/);
	assert.match(r.text, /\n {2}no {2}expected fail, got pass \(good 0\.95\)\n/);
	assert.doesNotMatch(r.text, /\bok\b.*expected/, "a control that hit is not a miss");
	assert.match(r.text, /\n2 of this run's items withheld/);
	assert.doesNotMatch(r.text, /checked —|\[good\]|\[verified\]/, "no verdict of the run's own items is printed");
	assert.match(r.text, /\nUNVERIFIED — these were not checked, do not treat them as clean\n {2}w0\n {2}w1$/, "the withheld rows are listed as unverified, the class every caller already refuses to call clean");
	const json = JSON.parse(r.json) as { judged: { id: string; outcome: string }[]; controls: { checked: number; missed: unknown[] } };
	assert.deepEqual(json.judged.map((j) => [j.id, j.outcome]), [["i0", "pass"], ["i1", "pass"]]);
	assert.deepEqual(json.controls, { checked: 2, missed: [{ id: "no", expect: "fail", got: "pass", label: "good", confidence: 0.95 }] });
});

test("under --soft a miss turns each asked item unverified, and keeps a decided or kept item's verdict", async () => {
	const cacheDir = freshCache();
	await runPack(pack, items(1), { root, apiKey: "k", cacheDir, fetch: judge().fetch });
	const decided: Item = { id: "d", where: "wd", claim: "cd", state: null, decided: { outcome: "fail", label: "no such file", detail: "gone" } };
	const real = [...items(2), decided];
	const run = await judgeWithControls(pack, real, controls, { root, apiKey: "k", cacheDir, soft: true, fetch: judge(new Set(["no"])).fetch });
	assert.deepEqual(run.judged.map((j) => [j.id, j.outcome]), [["i0", "pass"], ["i1", "unverified"], ["d", "fail"]]);
	assert.equal(run.judged[1]!.detail, "not checked (control no missed: the judge has moved from the pack's calibration) — handle this one yourself");
	assert.equal(run.controls.missed.length, 1);
	const r = report(pack, run, { soft: true, reused: 1 });
	assert.equal(r.code, EXIT.findings);
	assert.doesNotMatch(r.text, /CONTROLS MISSED/);
	assert.match(r.text, /UNVERIFIED[\s\S]*w1/);
});

test("under --soft an unreachable judge leaves the controls unchecked, not missed", async () => {
	const run = await judgeWithControls(pack, items(1), controls, {
		root, apiKey: "k", soft: true, retry: { maxRetries: 0, apiConnectionError: false },
		fetch: async () => { throw new TypeError("fetch failed"); },
	});
	assert.deepEqual(run.controls, { checked: 0, missed: [] });
	assert.doesNotMatch(run.judged[0]!.detail, /control/);
	assert.equal(report(pack, run, { soft: true, reused: 0 }).code, EXIT.findings);
});

test("a kept control costs no request on the next run, and the reuse count is the run's own items", async () => {
	const cacheDir = freshCache();
	const { seen, fetch } = judge();
	await judgeWithControls(pack, items(2), controls, { root, apiKey: "k", cacheDir, fetch });
	assert.equal(seen.calls, 4);
	const stats = { reused: 0, asked: 0 };
	const again = await judgeWithControls(pack, items(2), controls, { root, apiKey: "k", cacheDir, fetch, stats });
	assert.equal(seen.calls, 4);
	assert.deepEqual(stats, { reused: 2, asked: 0, kept: ["i0", "i1"] });
	assert.deepEqual(again.controls, { checked: 2, missed: [] });
});

test("a decider run counts an item kept only under the pack's model as asked: a miss withholds it under --soft", async () => {
	process.env.CORE_WORKFLOW_CLASSIFIER = "decider";
	try {
		const cacheDir = freshCache();
		const good = { verdict: { type: "choice", choice: "good", confidence: 0.95, probabilities: {} } };
		writeCached(cacheDir, pack, cacheKey(pack, items(1)[0]!.state, pack.model), good);
		const run = await judgeWithControls(pack, items(1), controls, { root, cacheDir, soft: true, fetch: judge(new Set(["no"])).fetch as never });
		assert.deepEqual(run.settled, [false]);
		assert.equal(run.judged[0]!.outcome, "unverified");
	} finally {
		process.env.CORE_WORKFLOW_CLASSIFIER = "typesafe";
	}
});

test("a pack without a controls file has none; a malformed one is a bad pack naming the file", () => {
	const dir = mkdtempSync(join(tmpdir(), "controls-"));
	assert.deepEqual(loadControls("absent", dir), []);
	writeFileSync(join(dir, "good.json"), JSON.stringify({ source: "s", items: [{ id: "a", state: { x: 1 }, expect: "review" }] }));
	assert.deepEqual(loadControls("good", dir), [{ id: "a", state: { x: 1 }, expect: "review" }]);
	const bad: Record<string, [string, RegExp]> = {
		unparseable: ["{", /not JSON/],
		noitems: [JSON.stringify({ source: "s" }), /no items array/],
		noid: [JSON.stringify({ items: [{ state: 1, expect: "pass" }] }), /item 0 has no id/],
		nostate: [JSON.stringify({ items: [{ id: "a", expect: "pass" }] }), /"a" has no state/],
		noexpect: [JSON.stringify({ items: [{ id: "a", state: 1 }] }), /"a" expects undefined/],
		unverified: [JSON.stringify({ items: [{ id: "a", state: 1, expect: "unverified" }] }), /"a" expects "unverified"/],
		twice: [JSON.stringify({ items: [{ id: "a", state: 1, expect: "pass" }, { id: "a", state: 2, expect: "fail" }] }), /"a" appears twice/],
	};
	for (const [name, [text, why]] of Object.entries(bad)) {
		writeFileSync(join(dir, `${name}.json`), text);
		let caught: unknown;
		try {
			loadControls(name, dir);
		} catch (e) {
			caught = e;
		}
		assert.ok(caught instanceof ExitError, `${name}: expected an ExitError`);
		assert.equal(caught.code, EXIT.badPack, name);
		assert.ok(caught.message.includes(join(dir, `${name}.json`)), `${name}: the message names the file`);
		assert.match(caught.message, why, name);
	}
});
