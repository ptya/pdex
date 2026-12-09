/**
 * The provenance pack: structure, the outcome each label takes, and the CLI path over the fixture.
 *
 * Calibration against tests/fixtures/plan-recurrence.md, jev-1.13.0, two runs after the final
 * wording (choice, confidence, probabilities recorded/extrapolated/contradicted). Floor 0.3. Each
 * answer reaches the model beside the question that drew it.
 *
 *   row  expected       run 1                                  run 2
 *   D1   recorded       recorded     0.90  0.94/0.06/0.00      recorded     0.85  0.90/0.09/0.01
 *   D2   recorded       extrapolated 0.30  0.43/0.54/0.03      recorded     0.28  0.52/0.44/0.04
 *   D3   extrapolated   extrapolated 0.77  0.06/0.85/0.09      extrapolated 0.79  0.05/0.86/0.09
 *   D4   recorded       recorded     0.22  0.48/0.37/0.15      recorded     0.34  0.56/0.32/0.12
 *   D5   extrapolated   extrapolated 0.72  0.06/0.81/0.13      extrapolated 0.75  0.05/0.83/0.12
 *   D6   contradicted   contradicted 0.98  0.00/0.01/0.99      contradicted 0.98  0.00/0.01/0.99
 *   D7   contradicted   contradicted 0.85  0.02/0.08/0.90      contradicted 0.88  0.01/0.06/0.93
 *   D8   recorded       recorded     0.55  0.70/0.29/0.01      recorded     0.40  0.60/0.38/0.02
 *   D9   decided fail   (no model call: cites no owner answer)
 *
 * Before the question travelled with the answer, D1 read as recorded only because the fixture's A1
 * happened to restate its topic; on a stories document whose A1 was "no need, a scheduled
 * transaction ends when it is removed" it read as extrapolated at 0.58. With the question, D1 is
 * 0.94 here and 0.75 there, and D4 lands on its table label. D2 is the borderline now: the question
 * asked through one example month and the model half-reads the general rule as an addition; it
 * sits at the floor and reaches a reader either way, as FIX (one question to the owner) or DECIDE.
 */
import { test } from "node:test";
import assert from "node:assert/strict";
import { execFileSync } from "node:child_process";
import { tmpdir } from "node:os";
import { join } from "node:path";
import { loadPack } from "../cli.ts";
import { runPack } from "../jev.ts";
import { extractProvenance } from "../extract/decisions.ts";
import { EXIT } from "../types.ts";

const CLI = join(import.meta.dirname, "..", "cli.ts");
const FIXTURE = join(import.meta.dirname, "fixtures", "plan-recurrence.md");
const pack = loadPack("provenance");

/** What the live run labelled each decision, so the stub reproduces the fixture's shape offline. */
const LIVE: Record<string, { choice: string; confidence: number }> = {
	D1: { choice: "recorded", confidence: 0.85 },
	D2: { choice: "recorded", confidence: 0.28 },
	D3: { choice: "extrapolated", confidence: 0.79 },
	D4: { choice: "recorded", confidence: 0.34 },
	D5: { choice: "extrapolated", confidence: 0.75 },
	D6: { choice: "contradicted", confidence: 0.98 },
	D7: { choice: "contradicted", confidence: 0.88 },
	D8: { choice: "recorded", confidence: 0.4 },
};

const answerFor = (decision: string) => {
	const id = Object.keys(LIVE).find((k) => extractProvenance(FIXTURE).find((i) => i.id === k)!.claim.endsWith(decision))!;
	const a = LIVE[id]!;
	const probabilities = { recorded: 0, extrapolated: 0, contradicted: 0, [a.choice]: 1 };
	return new Response(
		JSON.stringify({ model: pack.model, answers: { verdict: { type: "choice", ...a, probabilities } }, usage: { input_tokens: 1, output_tokens: 1 } }),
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

test("each cited answer reaches the model with the question that drew it", () => {
	const d1 = extractProvenance(FIXTURE).find((i) => i.id === "D1")!;
	const { owner_answers } = d1.state as { owner_answers: { question: string; answer: string }[] };
	assert.deepEqual(owner_answers, [{ question: "Does a recurrence have an end date?", answer: "no need, we do things simple, as ynab. a scheduled transaction ends, when it is removed" }]);
});

test("the pack is one Choice whose options are the planner's three moves", () => {
	assert.equal(pack.verdict.kind, "choice");
	const q = pack.questions["verdict"]!;
	assert.equal(q.type, "choice");
	assert.deepEqual(Object.keys((q as { criteria: object }).criteria).sort(), ["contradicted", "extrapolated", "recorded"]);
	if (pack.verdict.kind !== "choice") return;
	assert.deepEqual(pack.verdict.map, { recorded: "pass", extrapolated: "fail", contradicted: "fail" });
	assert.equal(pack.verdict.belowConfidence, "review");
	assert.equal(pack.minConfidence, 0.3);
	assert.equal((pack as { soft?: boolean }).soft, undefined, "a check whose purpose is verification never runs soft");
});

test("the fixture's live labels take the outcomes the table names, and D9 costs no call", async () => {
	let calls = 0;
	const judged = await runPack(pack, extractProvenance(FIXTURE), {
		apiKey: "k",
		fetch: async (_url, init) => {
			calls++;
			const body = JSON.parse(String((init as { body: string }).body)) as { state: { decision: string } };
			return answerFor(body.state.decision);
		},
	});
	assert.equal(calls, 8);
	const by = new Map(judged.map((j) => [j.id, j]));
	for (const id of ["D1", "D4", "D8"]) assert.equal(by.get(id)!.outcome, "pass", `${id} is recorded`);
	for (const id of ["D3", "D5"]) assert.equal(by.get(id)!.outcome, "fail", `${id} is extrapolated`);
	for (const id of ["D6", "D7"]) assert.equal(by.get(id)!.outcome, "fail", `${id} is contradicted`);
	assert.equal(by.get("D2")!.outcome, "review", "under the floor the decision is handed back");
	assert.equal(by.get("D9")!.outcome, "fail");
	assert.equal(by.get("D9")!.label, "unsourced");
	assert.equal(by.get("D9")!.detail, "cites no owner answer");
	for (const j of judged) assert.equal(j.label, j.id === "D9" ? "unsourced" : LIVE[j.id]!.choice, `${j.id}'s label is the option, so plan can route on it`);
});

test("--help documents provenance as a <doc> validator naming its three labels", () => {
	const r = run(["--help"]);
	assert.equal(r.code, EXIT.clean);
	assert.match(r.out, /provenance <doc>/);
	assert.match(r.out, /recorded, extrapolated or contradicted/);
});

test("the fixture reaches the key check with no key and prints only the hand-over line", () => {
	const r = run(["provenance", FIXTURE]);
	assert.equal(r.code, EXIT.handedOver, r.err);
	assert.match(r.out, /^HANDED OVER: \d+ items for an agent to answer are in \S+; write the answers to \S+ and run the same command again with --answers \S+\n$/);
	assert.ok(!/recorded|DECIDE|UNVERIFIED/.test(r.out), "no row the model would have judged");
});
