/**
 * The gaps pack: two Nouls under mode all, and the label that says which floor carried a pass.
 *
 * Calibration against tests/fixtures/plan-recurrence.md, jev-1.13.0; four runs after the final
 * wording, two sessions apart. Floors: answered 0.75, outside_scope 0.5.
 *
 *   row  expected               answered (runs)          outside_scope (runs)
 *   G1   unasked (fail)         0.44 0.45 0.61 0.61      0.12 0.15 0.13 0.13
 *   G2   pass, outside_scope    0.09 0.08 0.08 0.09      0.93 0.93 0.93 0.94
 *   G3   pass, answered         0.90 0.91 0.91 0.91      0.21 0.20 0.19 0.20
 *
 * G1's `answered` moved 0.16 between sessions on identical input, so its floor sits at 0.75 rather
 * than 0.5: a candidate the model is not sure is settled goes to the owner as a question.
 */
import { test } from "node:test";
import assert from "node:assert/strict";
import { execFileSync } from "node:child_process";
import { tmpdir } from "node:os";
import { join } from "node:path";
import { loadPack } from "../cli.ts";
import { runPack } from "../jev.ts";
import { extractGaps } from "../extract/decisions.ts";
import { EXIT } from "../types.ts";

const CLI = join(import.meta.dirname, "..", "cli.ts");
const FIXTURE = join(import.meta.dirname, "fixtures", "plan-recurrence.md");
const pack = loadPack("gaps");

/** The last run's values above, keyed by the candidate's distinguishing words. */
const LIVE: [RegExp, { answered: number; outside_scope: number }][] = [
	[/29 February/, { answered: 0.61, outside_scope: 0.13 }],
	[/emailed/, { answered: 0.08, outside_scope: 0.93 }],
	[/end date/, { answered: 0.91, outside_scope: 0.2 }],
];

const answerFor = (candidate: string) => {
	const live = LIVE.find(([re]) => re.test(candidate))![1];
	const answers = { answered: { type: "noul", noul: live.answered }, outside_scope: { type: "noul", noul: live.outside_scope } };
	return new Response(JSON.stringify({ model: pack.model, answers, usage: { input_tokens: 1, output_tokens: 1 } }), {
		status: 200,
		headers: { "content-type": "application/json" },
	});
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

test("the pack is two positive Nouls under mode all, failing as unasked", () => {
	assert.equal(pack.verdict.kind, "nouls");
	if (pack.verdict.kind !== "nouls") return;
	assert.equal(pack.verdict.mode, "all");
	assert.deepEqual(Object.keys(pack.verdict.failBelow).sort(), ["answered", "outside_scope"]);
	assert.equal(pack.verdict.failBelow["answered"], 0.75);
	assert.equal(pack.verdict.failBelow["outside_scope"], 0.5);
	assert.equal(pack.verdict.onFail, "fail");
	assert.equal(pack.verdict.failLabel, "unasked");
	assert.equal(Object.keys(pack.questions).length, 2, "no third question and no catch-all");
	for (const q of Object.values(pack.questions)) assert.equal(q.type, "noul");
	assert.equal((pack as { soft?: boolean }).soft, undefined);
});

test("the fixture's live values take the table's outcomes, and a pass names the floor that carried it", async () => {
	const judged = await runPack(pack, extractGaps(FIXTURE), {
		apiKey: "k",
		fetch: async (_url, init) => {
			const { state } = JSON.parse(String((init as { body: string }).body)) as { state: { candidate: string } };
			return answerFor(state.candidate);
		},
	});
	const by = new Map(judged.map((j) => [j.id, j]));
	assert.equal(by.get("G1")!.outcome, "fail");
	assert.equal(by.get("G1")!.label, "unasked");
	assert.match(by.get("G1")!.detail, /answered=0\.61 \(needs 0\.75\)/);
	assert.equal(by.get("G2")!.outcome, "pass");
	assert.equal(by.get("G2")!.label, "outside_scope");
	assert.equal(by.get("G3")!.outcome, "pass");
	assert.equal(by.get("G3")!.label, "answered");
});

test("--help documents gaps as a <doc> validator over the Gap candidates", () => {
	const r = run(["--help"]);
	assert.match(r.out, /gaps {7}<doc>/);
	assert.match(r.out, /Gap candidates/);
	assert.match(r.out, /never asked/);
});

test("the fixture reaches the key check with no key and prints no verdict", () => {
	const r = run(["gaps", FIXTURE]);
	assert.equal(r.code, EXIT.handedOver);
	assert.ok(!/unasked|answered|FIX/.test(r.out));
});
