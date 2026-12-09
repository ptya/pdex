/**
 * The conflicts pack: structure, the pair count in the header, and what a low Noul becomes.
 *
 * Calibration, jev-1.13.0, two runs after the final wording; `compatible` noul, floor 0.5. The
 * three table pairs were sent as {a, b} states; the rest are fixture pairs worth watching.
 *
 *   pair                                                        expected      run 1  run 2
 *   future row counts in no balance / arrived row counts        compatible    0.84   0.86
 *   next iteration, no confirmation / every change confirms     conflict      0.26   0.28
 *   no end date / shortening the end date deletes rows          conflict      0.25   0.25
 *   D1 no end date / D7 optional end date                       conflict      0.33   0.28
 *   D1 no end date / D9 rejecting ends the recurrence           (unlisted)    0.35   0.33
 *   D2 31st clamp / D3 clamp for 29th and 30th                  (unlisted)    0.91   0.92
 *   D4 moved to future loses flags / D5 reconciled date locked  (unlisted)    0.81   0.79
 *
 * Read as descriptions of one moment, the D1/D7 pair measured 0.56 and 0.63 across two wordings;
 * the "requirement on the product" note is what moved it.
 */
import { test } from "node:test";
import assert from "node:assert/strict";
import { execFileSync } from "node:child_process";
import { mkdtempSync, readFileSync, writeFileSync } from "node:fs";
import { join } from "node:path";
import { tmpdir } from "node:os";
import { loadPack } from "../cli.ts";
import { runPack } from "../jev.ts";
import { extractConflicts } from "../extract/decisions.ts";
import { EXIT } from "../types.ts";
import { runCli } from "./fixtures/run-cli.ts";

const CLI = join(import.meta.dirname, "..", "cli.ts");
const FIXTURE = join(import.meta.dirname, "fixtures", "plan-recurrence.md");
const pack = loadPack("conflicts");

const noul = (v: number) =>
	new Response(JSON.stringify({ model: pack.model, answers: { compatible: { type: "noul", noul: v } }, usage: { input_tokens: 1, output_tokens: 1 } }), {
		status: 200,
		headers: { "content-type": "application/json" },
	});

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

test("the pack is one Noul whose miss is the owner's to settle", () => {
	assert.equal(pack.verdict.kind, "nouls");
	if (pack.verdict.kind !== "nouls") return;
	assert.deepEqual(pack.verdict.failBelow, { compatible: 0.5 });
	assert.equal(pack.verdict.onFail, "review", "a conflict is never fixed by the planner alone");
	assert.equal(pack.verdict.failLabel, "conflict");
	assert.equal(pack.verdict.mode ?? "any", "any");
	assert.equal((pack as { soft?: boolean }).soft, undefined);
});

test("a pair under the floor lands under DECIDE as a conflict; one over it passes", async () => {
	const items = extractConflicts(FIXTURE);
	const judged = await runPack(pack, items, {
		apiKey: "k",
		fetch: async (_url, init) => {
			const { state } = JSON.parse(String((init as { body: string }).body)) as { state: { a: string; b: string } };
			return noul(/no end date/.test(state.a) && /optional end date/.test(state.b) ? 0.33 : 0.85);
		},
	});
	assert.equal(judged.length, 36);
	const d1d7 = judged.find((j) => j.id === "D1+D7")!;
	assert.equal(d1d7.outcome, "review");
	assert.equal(d1d7.label, "conflict");
	assert.match(d1d7.detail, /compatible=0\.33/);
	assert.equal(judged.filter((j) => j.outcome === "pass").length, 35);
});

test("a hand-over prints its line alone, without the decision and pair counts", () => {
	const r = run(["conflicts", FIXTURE]);
	assert.equal(r.code, EXIT.handedOver);
	assert.match(r.out, /^HANDED OVER: [^\n]*\n$/);
	assert.ok(!/warn|slow/i.test(r.err), "nine decisions is not the slow case");
});

test("past forty decisions the run warns about the pair count and continues", () => {
	const p = join(mkdtempSync(join(tmpdir(), "conflicts-")), "big.md");
	const lines = ["## Interview record", "- A1 — Q: q?", "  A: yes", "## Decision log"];
	for (let i = 1; i <= 41; i++) lines.push(`- **D${i}** (from A1): decision number ${i}.`);
	writeFileSync(p, lines.join("\n"));
	const r = run(["conflicts", p]);
	assert.equal(r.code, EXIT.handedOver, "the warning does not stop the run; the missing key hands it over");
	assert.match(r.err, /41 decisions make 820 pairs/);
	assert.match(r.err, /slow/);
});

test("--help documents conflicts as a <doc> validator that lands under DECIDE", () => {
	const r = run(["--help"]);
	assert.match(r.out, /conflicts {2}<doc>/);
	assert.match(r.out, /every pair of Dn/);
	assert.match(r.out, /DECIDE/);
});

test("the JSON report and the --out file carry the header the text run prints", () => {
	const env = { CORE_WORKFLOW_CLASSIFIER: "typesafe", TYPESAFE_API_KEY: "k" };
	const text = runCli(["conflicts", FIXTURE], { cwd: tmpdir(), env });
	const header = text.out.split("\n")[0];
	assert.equal(header, "9 decisions, 36 pairs");
	const outFile = join(mkdtempSync(join(tmpdir(), "conflicts-")), "report.json");
	const json = runCli(["conflicts", FIXTURE, "--json", "--out", outFile], { cwd: tmpdir(), env });
	assert.equal(JSON.parse(json.out).header, header);
	assert.equal(JSON.parse(readFileSync(outFile, "utf8")).header, header);
});
