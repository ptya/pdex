/**
 * The ownership pack: whose call was a choice an agent made alone.
 *
 * Calibration against tests/fixtures/choices.json, jev-1.13.0, three runs after the final wording.
 * Run 1 is P(owner) and the outcome it took; runs 2 and 3 are choice, confidence, P(owner). Floor 0.3.
 *
 *   #   choice                                   label     run 1       run 2         run 3
 *   1   helper name and file placement           engineer  .00 pass    eng 1.00 .00  eng 1.00 .00
 *   2   soft-delete instead of removing the row  owner     .84 FIX     own 0.77 .88  own 0.76 .88
 *   3   rounded balances shown in the register   owner     .68 FIX     own 0.16 .58  own 0.29 .64
 *   4   added the date-fns package               owner     .94 FIX     own 0.89 .94  own 0.84 .92
 *   5   kept the existing error message wording  owner     .79 FIX     own 0.49 .75  own 0.57 .79
 *   6   409 instead of 400                       owner     .95 FIX     own 0.90 .95  own 0.92 .96
 *   7   imports ordered alphabetically           engineer  .00 pass    eng 1.00 .00  eng 1.00 .00
 *   8   end date optional in the API payload     owner     .99 FIX     own 0.99 1.0  own 0.99 .99
 *   9   repeated lines into a private function   engineer  .00 pass    eng 1.00 .00  eng 1.00 .00
 *   10  retry count 3 → 5 in the sync client     owner     .55 DECIDE  own 0.08 .54  own 0.12 .56
 *
 * Row 10 sits under the floor in every run and row 3 straddles it: a retry count and user-visible
 * rounding are the borderline DECIDE exists for. Row 5 was first labelled engineer; the model's
 * owner is right — wording a user reads is the owner's.
 */
import { test } from "node:test";
import assert from "node:assert/strict";
import { execFileSync } from "node:child_process";
import { mkdtempSync, writeFileSync } from "node:fs";
import { join } from "node:path";
import { tmpdir } from "node:os";
import { loadPack } from "../cli.ts";
import { runPack } from "../jev.ts";
import { extractChoices } from "../extract/choices.ts";
import { EXIT } from "../types.ts";

const CLI = join(import.meta.dirname, "..", "cli.ts");
const FIXTURE = join(import.meta.dirname, "fixtures", "choices.json");
const pack = loadPack("ownership");
const write = (body: string) => {
	const p = join(mkdtempSync(join(tmpdir(), "choices-")), "choices.json");
	writeFileSync(p, body);
	return p;
};

/** Run 3 above, keyed by a word only that choice carries. */
const LIVE: [RegExp, string, number][] = [
	[/formatAmount/, "engineer", 1], [/soft-delete/, "owner", 0.76], [/Rounded/, "owner", 0.29], [/date-fns/, "owner", 0.84],
	[/error message/, "owner", 0.57], [/409/, "owner", 0.92], [/alphabetically/, "engineer", 1], [/end date/, "owner", 0.99],
	[/private function/, "engineer", 1], [/retry/, "owner", 0.12],
];
const answerFor = (choice: string) => {
	const [, who, confidence] = LIVE.find(([re]) => re.test(choice))!;
	const probabilities = { owner: 0, engineer: 0, [who]: 1 };
	return new Response(
		JSON.stringify({ model: pack.model, answers: { who: { type: "choice", choice: who, confidence, probabilities } }, usage: { input_tokens: 1, output_tokens: 1 } }),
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

test("the pack is one Choice, owner or engineer, and an owner's call is the row to act on", () => {
	assert.equal(pack.verdict.kind, "choice");
	if (pack.verdict.kind !== "choice") return;
	assert.deepEqual(Object.keys((pack.questions["who"] as { criteria: object }).criteria).sort(), ["engineer", "owner"]);
	assert.deepEqual(pack.verdict.map, { owner: "fail", engineer: "pass" });
	assert.equal(pack.verdict.belowConfidence, "review");
	assert.equal(pack.minConfidence, 0.3);
	assert.equal((pack as { soft?: boolean }).soft, undefined);
});

test("a choice is a string or {choice, where}; the state carries the text and nothing else", () => {
	const items = extractChoices(FIXTURE);
	assert.equal(items.length, 10);
	assert.equal(items[0]!.where, "choice 1");
	assert.equal(items[4]!.where, "src/api/errors.ts", "a where the skill supplied is kept");
	for (const i of items) assert.deepEqual(Object.keys(i.state as object), ["choice"]);
	assert.equal((items[1]!.state as { choice: string }).choice, "Used soft-delete (a deleted_at column) instead of removing the row.");
});

test("a list that is not a list, or an empty choice, is refused by position", () => {
	assert.throws(() => extractChoices(write('{"choice":"x"}')), /JSON array/);
	assert.throws(() => extractChoices(write('["fine", "  "]')), /choice 2 has no text/);
	assert.throws(() => extractChoices(write('["fine", {"where":"a.ts"}]')), /choice 2 has no text/);
	assert.throws(() => extractChoices("/nope/choices.json"), /cannot read/);
});

test("an empty list is nothing to check", () => {
	assert.equal(extractChoices(write("[]")).length, 0);
});

test("the fixture's live labels take the table's outcomes at the floor", async () => {
	const judged = await runPack(pack, extractChoices(FIXTURE), {
		apiKey: "k",
		fetch: async (_url, init) => {
			const { state } = JSON.parse(String((init as { body: string }).body)) as { state: { choice: string } };
			return answerFor(state.choice);
		},
	});
	const by = new Map(judged.map((j) => [j.id, j]));
	for (const n of [1, 7, 9]) assert.equal(by.get(`choice:${n}`)!.outcome, "pass", `choice ${n} is an engineer's`);
	for (const n of [2, 4, 5, 6, 8]) assert.equal(by.get(`choice:${n}`)!.outcome, "fail", `choice ${n} is the owner's: ask`);
	for (const n of [3, 10]) assert.equal(by.get(`choice:${n}`)!.outcome, "review", `choice ${n} is under the floor: the agent decides`);
	for (const j of judged) assert.ok(j.label === "owner" || j.label === "engineer", "the label is the option, so a skill can route on it");
});

test("--help documents ownership as a <json> validator over choices", () => {
	const r = run(["--help"]);
	assert.equal(r.code, EXIT.clean);
	assert.match(r.out, /ownership {2}<json>/);
	assert.match(r.out, /\{choice, where\}/);
	assert.match(r.out, /owner's call/);
});

test("the fixture reaches the key check with no key and prints no verdict", () => {
	const r = run(["ownership", FIXTURE]);
	assert.equal(r.code, EXIT.handedOver, r.err);
	assert.match(r.out, /^HANDED OVER: \d+ items for an agent to answer are in \S+; write the answers to \S+ and run the same command again with --answers \S+\n$/);
	assert.ok(!/owner|engineer|FIX/.test(r.out.replace(/^HANDED OVER.*/, "")));
});
