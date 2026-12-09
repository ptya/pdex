/** Argument handling, the report a caller reads, and the exit-code contract. */
import { test } from "node:test";
import assert from "node:assert/strict";
import { execFileSync } from "node:child_process";
import { existsSync, mkdtempSync, readFileSync, symlinkSync, writeFileSync } from "node:fs";
import { join } from "node:path";
import { tmpdir } from "node:os";
import { parseArgs, render, loadControls, loadPack, packNames } from "../cli.ts";
import { cacheKey, writeCached } from "../cache.ts";
import { selectAdapter } from "../classifier.ts";
import { extractCitations } from "../extract/citations.ts";
import { isDeepStrictEqual } from "node:util";
import { extractFindings } from "../extract/findings.ts";
import { EXIT, ExitError, type Control, type Judged } from "../types.ts";

const CLI = join(import.meta.dirname, "..", "cli.ts");
const ROOT = join(import.meta.dirname, "fixtures", "proj");

/** Run the CLI with no key and an empty cache, or `cache` when given, so nothing in this suite reaches the network or a real answer. */
function run(args: string[], cache = mkdtempSync(join(tmpdir(), "validate-cache-")), cli = CLI): { code: number; out: string; err: string } {
	const env: NodeJS.ProcessEnv = { ...process.env, XDG_CACHE_HOME: cache };
	delete env.TYPESAFE_API_KEY;
	delete env.PERPLEXITY_API_KEY;
	delete env.CORE_WORKFLOW_CLASSIFIER;
	try {
		const out = execFileSync(process.execPath, [cli, ...args], { encoding: "utf8", env, stdio: ["ignore", "pipe", "pipe"] });
		return { code: 0, out, err: "" };
	} catch (e) {
		const x = e as { status: number; stdout: string; stderr: string };
		return { code: x.status, out: x.stdout ?? "", err: x.stderr ?? "" };
	}
}

const caught = (fn: () => unknown): ExitError => {
	try {
		fn();
	} catch (e) {
		if (e instanceof ExitError) return e;
		throw e;
	}
	throw new Error("expected an ExitError");
};

test("an unknown validator names the ones that exist", () => {
	const e = caught(() => parseArgs(["nope", "x"]));
	assert.equal(e.code, EXIT.usage);
	for (const id of packNames()) assert.match(e.message, new RegExp(id));
});

test("an unknown option and a bad concurrency are usage errors", () => {
	assert.equal(caught(() => parseArgs(["citations", "d.md", "--wat"])).code, EXIT.usage);
	assert.equal(caught(() => parseArgs(["citations", "d.md", "--concurrency", "0"])).code, EXIT.usage);
	assert.equal(caught(() => parseArgs([])).code, EXIT.usage);
});

test("options are parsed off the positionals", () => {
	const a = parseArgs(["citations", "plan.md", "--root", ROOT, "--json", "--concurrency", "4"]);
	assert.equal(a.validator, "citations");
	assert.equal(a.input, "plan.md");
	assert.equal(a.json, true);
	assert.equal(a.concurrency, 4);
});

test("the report separates what to fix from what to decide, and never calls unverified clean", () => {
	const judged: Judged[] = [
		{ id: "1", where: "a.ts:1", claim: "c1", outcome: "pass", label: "verified", detail: "d" },
		{ id: "2", where: "b.ts:2", claim: "c2", outcome: "fail", label: "contradicted", detail: "d" },
		{ id: "3", where: "c.ts:3", claim: "c3", outcome: "review", label: "verified", detail: "d" },
		{ id: "4", where: "d.ts:4", claim: "c4", outcome: "unverified", label: "unverified", detail: "d" },
	];
	const text = render(loadPack("citations"), judged);
	assert.match(text, /1 to fix, 1 for you to decide, 1 clean/);
	assert.match(text, /FIX[\s\S]*b\.ts:2/);
	assert.match(text, /DECIDE[\s\S]*c\.ts:3/);
	assert.match(text, /UNVERIFIED — these were not checked, do not treat them as clean[\s\S]*d\.ts:4/);
});

test("--help exits clean and lists the validators", () => {
	const r = run(["--help"]);
	assert.equal(r.code, EXIT.clean);
	assert.match(r.out, /XDG_CACHE_HOME .*core-workflow\/validate/, "the contract names where answers are written");
	assert.match(r.out, /citations/);
});

test("the CLI runs when its path goes through a symlink", () => {
	const link = join(mkdtempSync(join(tmpdir(), "cli-link-")), "validate");
	symlinkSync(join(import.meta.dirname, ".."), link, "dir");
	const r = run(["--help"], undefined, join(link, "cli.ts"));
	assert.equal(r.code, EXIT.clean);
	assert.match(r.out, /citations/);
});

test("--help says a hand-over removes an answers file already at the answers path, and the exit when it cannot", () => {
	const help = run(["--help"]).out;
	const handOver = help.slice(help.indexOf("\nHand-over\n"), help.indexOf("\nControls\n")).replace(/\s+/g, " ");
	assert.match(handOver, /answers file already at <answers> is removed/);
	assert.match(handOver, /cannot be removed stops the run with exit 3/);
});

test("a document with no citations is 'nothing to check', not a pass", () => {
	const p = join(mkdtempSync(join(tmpdir(), "cli-")), "d.md");
	writeFileSync(p, "Prose with no locations in it at all.\n");
	const r = run(["citations", p, "--root", ROOT]);
	assert.equal(r.code, EXIT.nothingToCheck);
	assert.match(r.out, /nothing to check/);
});

test("specs with nothing to check says what it looked for and what it found instead", () => {
	const p = join(mkdtempSync(join(tmpdir(), "cli-")), "plan.md");
	writeFileSync(p, "## Tasks\n- [ ] **C-1 · Build**\n  - **Acceptance criteria:** the count is 3.\n");
	const r = run(["specs", p]);
	assert.equal(r.code, EXIT.nothingToCheck);
	assert.match(r.out, /nothing to check\.\n1 line names acceptance criteria, but none in that shape/);
	assert.match(r.out, /A spec is a heading/);
});

test("--no-cache is an option, and the cache is on without it", () => {
	assert.equal(parseArgs(["comments"]).cache, true);
	assert.equal(parseArgs(["comments", "--no-cache"]).cache, false);
});

test("an unreadable input exits 3", () => {
	assert.equal(run(["citations", "/nope/missing.md", "--root", ROOT]).code, EXIT.inputUnreadable);
});

test("work to do with no API key hands the questions over: one line, exit 9, no verdict", () => {
	const p = join(mkdtempSync(join(tmpdir(), "cli-")), "d.md");
	writeFileSync(p, "Summed at `src/app.ts:2`.\n");
	const r = run(["citations", p, "--root", ROOT]);
	assert.equal(r.code, EXIT.handedOver);
	assert.match(r.out, /^HANDED OVER: 5 items for an agent to answer are in \S+; write the answers to \S+ and run the same command again with --answers \S+\n$/);
	assert.ok(!/verified/.test(r.out), "a run that verified nothing must not print a verdict");
});

test("a path carrying shell metacharacters is read, never executed", () => {
	const dir = mkdtempSync(join(tmpdir(), "cli-"));
	const marker = join(dir, "pwned");
	const p = join(dir, "a b;touch `echo x`.md");
	writeFileSync(p, "Summed at `src/app.ts:2`.\n");
	const r = run(["citations", `${p}; touch ${marker}`, "--root", ROOT]);
	assert.equal(r.code, EXIT.inputUnreadable, "the whole string is one path, not a command line");
	assert.ok(!existsSync(marker), "a side effect means the path reached a shell");
});

test("--range takes <base>..<head>, for comments only, and never with --diff", () => {
	assert.equal(parseArgs(["comments", "--range", "main..feature"]).range, "main..feature");
	assert.equal(parseArgs(["comments", "--range", "a...b"]).range, "a...b");
	for (const bad of ["main", "..b", "a..", "-x..b", "a b..c"])
		assert.equal(caught(() => parseArgs(["comments", "--range", bad])).code, EXIT.usage, bad);
	assert.equal(caught(() => parseArgs(["citations", "d.md", "--range", "a..b"])).code, EXIT.usage);
	assert.equal(caught(() => parseArgs(["comments", "--range", "a..b", "--diff", "d"])).code, EXIT.usage);
});

test("comments --range judges the range's added comments, not the working tree's", () => {
	const repo = mkdtempSync(join(tmpdir(), "cli-range-"));
	const git = (...args: string[]) =>
		execFileSync("git", ["-c", "user.name=t", "-c", "user.email=t@localhost", ...args], { cwd: repo, encoding: "utf8" });
	git("init", "-q");
	writeFileSync(join(repo, "a.ts"), "export const a = 1;\n");
	git("add", "-A");
	git("commit", "-qm", "base");
	writeFileSync(join(repo, "a.ts"), "// Committed comment.\nexport const a = 1;\n");
	git("commit", "-qam", "chunk");
	writeFileSync(join(repo, "b.ts"), "// Uncommitted comment.\nexport const b = 2;\n");
	const out = join(repo, "..", `${repo.split("/").pop()}-out.json`);
	const r = answered(["comments", "--root", repo, "--range", "HEAD~1..HEAD", "--soft", "--out", out]);
	assert.equal(r.code, EXIT.findings, r.err);
	const ids = (JSON.parse(readFileSync(out, "utf8")) as { judged: Judged[] }).judged.map((j) => j.id);
	assert.deepEqual(ids, ["a.ts:1"]);
	assert.match(r.out, /a\.ts:1  \[delete\]/);
});

test("a run's JSON reports its controls and keeps them out of its verdicts", () => {
	const dir = mkdtempSync(join(tmpdir(), "cli-"));
	const p = join(dir, "d.md");
	writeFileSync(p, "Summed at `src/app.ts:2`.\n");
	const r = answered(["citations", p, "--root", ROOT, "--soft", "--json"]);
	assert.equal(r.code, EXIT.findings, r.err);
	const json = JSON.parse(r.out) as { judged: Judged[]; controls: { checked: number; missed: unknown[] } };
	assert.deepEqual(json.controls, { checked: loadControls("citations").length, missed: [] }, "the answered controls are checked, none missed");
	assert.deepEqual(json.judged.map((j) => j.where), ["src/app.ts:2"]);
});

test("a run judges the pack's controls from kept answers; a miss withholds its verdicts and exits 7", async () => {
	const pack = loadPack("citations");
	const model = (await selectAdapter(ROOT)).model ?? pack.model;
	const controls = loadControls("citations");
	assert.ok(controls.length > 0, "this test runs the controls in controls/citations.json");
	const v = pack.verdict;
	assert.equal(v.kind, "choice");
	if (v.kind !== "choice") return;
	const passing = Object.keys(v.map).find((k) => v.map[k] === "pass")!;
	const doc = join(mkdtempSync(join(tmpdir(), "cli-")), "d.md");
	writeFileSync(doc, "Summed at `src/app.ts:2`.\n");
	const keep = (choiceFor: (c: Control) => [string, number]): string => {
		const xdg = mkdtempSync(join(tmpdir(), "validate-cache-"));
		const put = (state: unknown, [choice, confidence]: [string, number]) =>
			writeCached(join(xdg, "core-workflow", "validate"), pack, cacheKey(pack, state, model), {
				[v.question]: { type: "choice", choice, confidence, probabilities: { [choice]: confidence } },
			});
		for (const i of extractCitations(doc, ROOT)) put(i.state, [passing, 0.99]);
		for (const c of controls) put(c.state, choiceFor(c));
		return xdg;
	};
	const hitting = (c: Control): [string, number] => {
		const k = Object.keys(v.map).find((o) => v.map[o] === c.expect);
		return k ? [k, 0.99] : [passing, 0.01];
	};
	const hit = run(["citations", doc, "--root", ROOT, "--json"], keep(hitting));
	assert.equal(hit.code, EXIT.clean, hit.err);
	const json = JSON.parse(hit.out) as { judged: Judged[]; controls: { checked: number; missed: unknown[] } };
	assert.deepEqual(json.controls, { checked: controls.length, missed: [] });
	assert.deepEqual(json.judged.map((j) => j.where), ["src/app.ts:2"]);

	const missed = run(["citations", doc, "--root", ROOT], keep(() => [passing, 0.99]));
	assert.equal(missed.code, EXIT.controlsMissed, missed.err);
	assert.match(missed.out, /CONTROLS MISSED/);
	for (const c of controls.filter((c) => c.expect !== "pass")) assert.ok(missed.out.includes(`  ${c.id}  expected ${c.expect}, got pass`), c.id);
	assert.match(missed.out, /UNVERIFIED — these were not checked, do not treat them as clean\n {2}src\/app\.ts:2/);
	assert.doesNotMatch(missed.out, /\[verified\]|\[unsupported\]|claim:/, "the row is listed, its verdict is not");
});

test("findings --diff marks each row's scope in the JSON and names only the outside rows in the text", () => {
	const dir = mkdtempSync(join(tmpdir(), "cli-scope-"));
	const diff = join(dir, "d.diff");
	writeFileSync(diff, "--- a/src/app.ts\n+++ b/src/app.ts\n@@ -1,2 +1,2 @@\n export function total(items: number[]): number {\n+\treturn items.reduce((a, b) => a + b, 0);\n");
	const findings = join(dir, "f.json");
	writeFileSync(findings, JSON.stringify([{ headline: "h", what: "src/app.ts:2 sums wrong", why: "w" }, { headline: "h", what: "src/app.ts:4 is off", why: "w" }]));
	const out = join(dir, "out.json");
	const r = answered(["findings", findings, "--root", ROOT, "--diff", diff, "--soft", "--out", out]);
	assert.equal(r.code, EXIT.findings, r.err);
	const judged = (JSON.parse(readFileSync(out, "utf8")) as { judged: Judged[] }).judged;
	assert.deepEqual(judged.map((j) => j.scope), ["in the diff", "outside the diff"]);
	assert.equal(r.out.match(/outside the diff/g)?.length, 1);
	assert.equal(parseArgs(["findings", "f.json", "--range", "a..b"]).range, "a..b", "findings takes --range");
});

test("a confirmed finding outside the diff is printed under its own heading, since a pass is otherwise silent", async () => {
	const pack = loadPack("findings");
	const model = (await selectAdapter(ROOT)).model ?? pack.model;
	const v = pack.verdict;
	if (v.kind !== "choice") throw new Error("findings is a choice pack");
	const passing = Object.keys(v.map).find((k) => v.map[k] === "pass")!;
	const dir = mkdtempSync(join(tmpdir(), "cli-outside-"));
	const diff = join(dir, "d.diff");
	writeFileSync(diff, "--- a/src/app.ts\n+++ b/src/app.ts\n@@ -1,2 +1,2 @@\n export function total(items: number[]): number {\n+\treturn items.reduce((a, b) => a + b, 0);\n");
	const findings = join(dir, "f.json");
	writeFileSync(findings, JSON.stringify([{ headline: "h", what: "src/app.ts:4 is off", why: "w" }]));
	const xdg = mkdtempSync(join(tmpdir(), "validate-cache-"));
	const put = (state: unknown, choice: string) =>
		writeCached(join(xdg, "core-workflow", "validate"), pack, cacheKey(pack, state, model), {
			[v.question]: { type: "choice", choice, confidence: 0.99, probabilities: { [choice]: 0.99 } },
		});
	for (const i of extractFindings(findings, ROOT)) put(i.state, passing);
	for (const c of loadControls("findings")) put(c.state, Object.keys(v.map).find((o) => v.map[o] === c.expect)!);
	const r = run(["findings", findings, "--root", ROOT, "--diff", diff], xdg);
	assert.equal(r.code, EXIT.clean, r.err);
	assert.match(r.out, /OUTSIDE THE DIFF[^\n]*\n {2}src\/app\.ts:4 {2}\[present\]/);
	const inside = run(["findings", findings, "--root", ROOT, "--diff", diff.replace(/d\.diff$/, "e.diff")], xdg);
	assert.equal(inside.code, EXIT.inputUnreadable, "a missing diff file is unreadable, never a silent in-the-diff");
});

test("with no classifier the UNVERIFIED line counts only the items that would be sent, not the cached ones", async () => {
	const pack = loadPack("citations");
	const model = (await selectAdapter(ROOT)).model ?? pack.model;
	const v = pack.verdict;
	if (v.kind !== "choice") throw new Error("citations is a choice pack");
	const passing = Object.keys(v.map).find((k) => v.map[k] === "pass")!;
	const doc = join(mkdtempSync(join(tmpdir(), "cli-")), "d.md");
	writeFileSync(doc, "Summed at `src/app.ts:2`, and `src/app.ts:3`.\n");
	const items = extractCitations(doc, ROOT);
	assert.equal(items.length, 2);
	const xdg = mkdtempSync(join(tmpdir(), "validate-cache-"));
	writeCached(join(xdg, "core-workflow", "validate"), pack, cacheKey(pack, items[0]!.state, model), {
		[v.question]: { type: "choice", choice: passing, confidence: 0.99, probabilities: { [passing]: 0.99 } },
	});
	const r = run(["citations", doc, "--root", ROOT], xdg);
	assert.equal(r.code, EXIT.handedOver, r.err);
	assert.match(r.out, /^HANDED OVER: 5 items /, "the item the cache lacks and the four controls");
});

interface HandedOver {
	questions: Record<string, { type: string; criteria: Record<string, string> }>;
	items: { id: string; state: unknown }[];
}

/**
 * A run with no key hands its questions over; this runs it, answers the file as an agent would
 * (each of the pack's controls as it expects, every other item with a failing choice) and runs
 * the same command again with --answers, so the report is the one a classifier's answers give.
 */
function answered(args: string[]): { code: number; out: string; err: string } {
	const first = run(args);
	assert.equal(first.code, EXIT.handedOver, first.out + first.err);
	const [, file, answers] = /are in (\S+); write the answers to (\S+) and/.exec(first.out + first.err)!;
	const doc = JSON.parse(readFileSync(file!, "utf8")) as HandedOver;
	const pack = loadPack(args[0]!);
	const controls = loadControls(args[0]!);
	const v = pack.verdict;
	assert.equal(v.kind, "choice");
	if (v.kind !== "choice") throw new Error("a choice pack");
	const choiceFor = (expect: string | undefined, criteria: Record<string, string>): string =>
		Object.keys(criteria).find((k) => (expect === undefined ? v.map[k] !== "pass" : v.map[k] === expect))!;
	const body = Object.fromEntries(
		doc.items.map(({ id, state }) => {
			const control = controls.find((c) => isDeepStrictEqual(c.state, state));
			return [id, Object.fromEntries(Object.entries(doc.questions).map(([qid, q]) => [qid, { choice: choiceFor(control?.expect, q.criteria), certainty: "certain" }]))];
		}),
	);
	writeFileSync(answers!, JSON.stringify({ answers: body }));
	return run([...args, "--answers", answers!]);
}
