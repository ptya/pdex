/**
 * The material pack: each change since the stamp, against the finalized text recovered from git.
 *
 * The fixture is a git repository built at test time, so the "finalized text in the oldest commit
 * carrying the stamp" path is exercised for real and never reaches the network.
 *
 * Calibration, jev-1.13.0, against a scratch repository holding a finalized F-002-shaped plan and
 * five edits since; `cosmetic` noul, floor 0.5, three runs after the final wording.
 *
 *   hunk                                                        expected   run 1  run 2  run 3
 *   "grep for an existing one and use it" → "… one first and …"  cosmetic   pass   pass   0.95
 *   D12 added: rejecting an occurrence removes one row           material   0.11   0.10   0.10
 *   Goal line gains "(see the mock in F-002_mocks)"              cosmetic   pass   pass   0.65
 *   criterion gains "and a toast announces it"                   material   0.03   0.03   0.03
 *   C-4 Catch-up compartment added                               material   0.03   0.03   0.03
 *
 * Runs 1 and 2 are the report, which prints a passing Noul's value nowhere; run 3 read the raw
 * answers. Before hunks carried both sides, the same rewordings measured 0.09–0.14 as isolated
 * removals and additions, all material.
 */
import { test } from "node:test";
import assert from "node:assert/strict";
import { execFileSync } from "node:child_process";
import { mkdtempSync, writeFileSync, readFileSync } from "node:fs";
import { join } from "node:path";
import { tmpdir } from "node:os";
import { loadPack } from "../cli.ts";
import { runPack } from "../jev.ts";
import { extractMaterial, finalizedText, unledgered } from "../extract/material.ts";
import { EXIT } from "../types.ts";

const CLI = join(import.meta.dirname, "..", "cli.ts");
const pack = loadPack("material");
const STAMP = "> Finalized 2026-09-10, checksum 123456-789";

const FINALIZED = [
	"# Plan: recurrence",
	STAMP,
	"",
	"## Working Rules",
	"",
	"Grep before adding a helper.",
	"",
	"### C-1: Series service",
	"",
	"**Acceptance criteria:** a series has a start date and one of five periods.",
	"**Verification:** pnpm test series",
	"",
	"### C-2: Register row",
	"",
	"**Acceptance criteria:** the next occurrence shows in the register.",
	"",
].join("\n");

function git(dir: string, ...args: string[]): string {
	return execFileSync("git", ["-C", dir, ...args], { encoding: "utf8", stdio: ["ignore", "pipe", "ignore"] });
}

/** A repo whose HEAD holds the finalized document; the caller then edits the working copy. */
function repo(finalized = FINALIZED): { dir: string; doc: string } {
	const dir = mkdtempSync(join(tmpdir(), "material-"));
	git(dir, "init", "-q");
	git(dir, "config", "user.email", "t@example.com");
	git(dir, "config", "user.name", "t");
	git(dir, "config", "commit.gpgsign", "false");
	const doc = join(dir, "plan.md");
	writeFileSync(doc, finalized);
	git(dir, "add", "plan.md");
	git(dir, "commit", "-q", "-m", "finalized");
	return { dir, doc };
}

function run(args: string[], cwd: string): { code: number; out: string; err: string } {
	const env: NodeJS.ProcessEnv = { ...process.env, XDG_CACHE_HOME: join(tmpdir(), `validate-test-cache-${process.pid}`) };
	delete env.TYPESAFE_API_KEY;
	delete env.PERPLEXITY_API_KEY;
	delete env.CORE_WORKFLOW_CLASSIFIER;
	try {
		return { code: 0, out: execFileSync(process.execPath, [CLI, ...args], { encoding: "utf8", env, cwd, stdio: ["ignore", "pipe", "pipe"] }), err: "" };
	} catch (e) {
		const x = e as { status: number; stdout: string; stderr: string };
		return { code: x.status, out: x.stdout ?? "", err: x.stderr ?? "" };
	}
}

test("the pack is one Noul asking for the good state, soft, failing as material", () => {
	assert.equal(pack.verdict.kind, "nouls");
	if (pack.verdict.kind !== "nouls") return;
	assert.deepEqual(pack.verdict.failBelow, { cosmetic: 0.5 }, "the gate fails under a floor, so the question names the state that passes");
	assert.equal(pack.verdict.onFail, "fail");
	assert.equal(pack.verdict.failLabel, "material");
	assert.equal((pack as { soft?: boolean }).soft, true, "the caller's answer without the model is to run the pass");
});

test("the finalized text is the oldest commit carrying the stamp, even after later commits", () => {
	const { dir, doc } = repo();
	writeFileSync(doc, FINALIZED.replace("Grep before adding a helper.", "Grep before adding a helper. Always."));
	git(dir, "commit", "-q", "-am", "later edit");
	const text = finalizedText(doc, STAMP);
	assert.ok(text?.includes("Grep before adding a helper.\n"), "the first commit's text");
	assert.ok(!text?.includes("Always."), "not the later commit's");
});

test("each place the texts differ is one item carrying both sides; whitespace and the stamp are not", () => {
	const { doc } = repo();
	writeFileSync(
		doc,
		FINALIZED
			.replace("**Acceptance criteria:** the next occurrence shows in the register.", "**Acceptance criteria:** the next occurrence shows in the register.\n**Verification:** pnpm test register")
			.replace("Grep before adding a helper.", "")
			.replace("**Verification:** pnpm test series", "**Verification:**  pnpm  test series")
			.replace("### C-2", "\n\n### C-2"),
	);
	const items = extractMaterial(doc);
	const states = items.map((i) => i.state as { before: string; after: string });
	assert.equal(items.length, 2, items.map((i) => i.claim).join(" | "));
	const added = items.find((i) => i.id.startsWith("added:"))!;
	assert.deepEqual(added.state, { before: "", after: "**Verification:** pnpm test register" });
	const removed = items.find((i) => i.id.startsWith("removed:"))!;
	assert.deepEqual(removed.state, { before: "Grep before adding a helper.", after: "" });
	for (const st of states) assert.deepEqual(Object.keys(st).sort(), ["after", "before"]);
	assert.ok(!items.some((i) => /pnpm  test/.test((i.state as { after: string }).after)), "a whitespace-only change is decided cosmetic in code");
});

test("a reworded line is one hunk with both sides, never a removal and an addition apart", () => {
	const { doc } = repo();
	writeFileSync(doc, FINALIZED.replace("Grep before adding a helper.", "Grep for an existing helper before adding one."));
	const items = extractMaterial(doc);
	assert.equal(items.length, 1);
	assert.equal(items[0]!.id, "changed:5");
	assert.deepEqual(items[0]!.state, { before: "Grep before adding a helper.", after: "Grep for an existing helper before adding one." });
});

const LEDGER = [
	"### C-3: Toast",
	"",
	"- [ ] **Goal:** a toast announces each landed row.",
	"  - [ ] Owner's call: one toast per person.",
	"",
	"| Task | Consumes            | Start now?  |",
	"| ---- | ------------------- | ----------- |",
	"| C-1  | —                   | **yes**     |",
	"| C-3  | `P-SERIES`          | after C-1   |",
	"",
	"| Id | Question        | Status |",
	"| -- | --------------- | ------ |",
	"| Q1 | One toast each? | open   |",
	"",
	"**Frontier:** C-1, and C-2 once",
	"its mock lands.",
	"",
].join("\n");

test("ledger status a tick writes is decided cosmetic in code; a spec change beside it is not", () => {
	const { doc } = repo(FINALIZED + LEDGER);
	const tick = (FINALIZED + LEDGER)
		.replace("- [ ] **Goal:**", "- [x] **Goal:**")
		.replace("  - [ ] Owner's call", "  - [X] Owner's call")
		.replace("| C-1  | —                   | **yes**     |", "| C-1  | —                   | done        |")
		.replace("| C-3  | `P-SERIES`          | after C-1   |", "| C-3  | `P-SERIES`          | **yes**     |")
		.replace("**Frontier:** C-1, and C-2 once\nits mock lands.", "**Frontier:** C-3.");
	writeFileSync(doc, tick);
	assert.deepEqual(extractMaterial(doc), [], "ticks, the start-now column and the Frontier are bookkeeping");

	writeFileSync(
		doc,
		tick
			.replace("| C-3  | `P-SERIES`          | **yes**     |", "| C-3  | `P-SERIES`, `P-MOCK` | **yes**     |")
			.replace("| Q1 | One toast each? | open   |", "| Q1 | One toast each? | answered |")
			.replace("- [x] **Goal:** a toast announces each landed row.", "- [x] **Goal:** a toast announces each landed row once.")
			.replace("**Frontier:** C-3.", "**Frontier:** C-3.\n\n**Recorded while building:** the toast needs Node 24."),
	);
	const claims = extractMaterial(doc).map((i) => (i.state as { after: string }).after);
	assert.equal(claims.length, 4, claims.join(" | "));
	assert.ok(claims.some((c) => c.includes("P-MOCK")), "a Consumes cell is spec, whatever the start-now cell beside it says");
	assert.ok(claims.some((c) => c.includes("answered")), "a Status column is not the start-now column");
	assert.ok(claims.some((c) => c.includes("landed row once")), "a ticked line whose text also changed is judged");
	assert.ok(claims.some((c) => c.includes("Recorded while building")), "what building taught is judged");
});

test("unledgered keeps one line per line and leaves a table with no start-now column alone", () => {
	const lines = LEDGER.split("\n");
	const out = unledgered(lines);
	assert.equal(out.length, lines.length);
	assert.equal(out[lines.indexOf("| Q1 | One toast each? | open   |")], "| Q1 | One toast each? | open   |");
	assert.equal(out[lines.indexOf("its mock lands.")], "", "a wrapped Frontier line goes with it");
	assert.equal(out[lines.indexOf("### C-3: Toast")], "### C-3: Toast");
});

test("the stamp and material agree on what is ledger: --check reads fresh exactly when material finds nothing", () => {
	const STAMPER = join(import.meta.dirname, "..", "..", "..", "skills", "finalize-plan", "scripts", "finalize-stamp.sh");
	const tick = (t: string) =>
		t
			.replace("- [ ] **Goal:**", "- [x] **Goal:**")
			.replace("| C-1  | —                   | **yes**     |", "| C-1  | — | done |")
			.replace("**Frontier:** C-1, and C-2 once\nits mock lands.", "**Frontier:** C-3.");
	const edits: [string, (t: string) => string][] = [
		["tick", tick],
		["whitespace", (t) => t.replace("one of five periods.", "one  of five periods.  ").replace("### C-2", "\n### C-2")],
		["a checkbox added", (t) => t.replace("  - [ ] Owner's call", "  - [ ] A new call.\n  - [ ] Owner's call")],
		["a Consumes cell", (t) => tick(t).replace("| C-3  | `P-SERIES`          |", "| C-3  | `P-SERIES`, `P-MOCK` |")],
		["a Status cell", (t) => t.replace("| open   |", "| answered |")],
		["a criterion", (t) => tick(t).replace("one of five periods.", "one of six periods.")],
		["a note", (t) => tick(t) + "\n**Recorded while building:** Node 24.\n"],
	];
	for (const [name, edit] of edits) {
		const dir = mkdtempSync(join(tmpdir(), "material-parity-"));
		git(dir, "init", "-q");
		git(dir, "config", "user.email", "t@example.com");
		git(dir, "config", "user.name", "t");
		git(dir, "config", "commit.gpgsign", "false");
		const doc = join(dir, "plan.md");
		writeFileSync(doc, (FINALIZED + LEDGER).replace(`${STAMP}\n`, ""));
		execFileSync("sh", [STAMPER, "--stamp", doc], { stdio: "ignore" });
		git(dir, "add", "plan.md");
		git(dir, "commit", "-q", "-m", "finalized");
		writeFileSync(doc, edit(readFileSync(doc, "utf8")));
		let fresh = true;
		try {
			execFileSync("sh", [STAMPER, "--check", doc], { stdio: "ignore" });
		} catch {
			fresh = false;
		}
		assert.equal(fresh, extractMaterial(doc).length === 0, `${name}: --check ${fresh ? "fresh" : "stale"}, material disagrees`);
	}
});

test("a re-stamp with a new date is not a change", () => {
	const { doc } = repo();
	writeFileSync(doc, FINALIZED.replace(STAMP, "> Finalized 2026-09-24, checksum 123456-789"));
	assert.equal(extractMaterial(doc).length, 0);
});

test("a finalized text that was never committed is decided material without a model call", () => {
	const dir = mkdtempSync(join(tmpdir(), "material-"));
	git(dir, "init", "-q");
	const doc = join(dir, "plan.md");
	writeFileSync(doc, FINALIZED);
	const items = extractMaterial(doc);
	assert.equal(items.length, 1);
	assert.equal(items[0]!.decided?.outcome, "fail");
	assert.equal(items[0]!.decided?.label, "material");
	assert.match(items[0]!.decided!.detail, /not in git history/);
});

test("a document with no stamp is refused: the stamp script answers that case", () => {
	const { doc } = repo();
	writeFileSync(doc, FINALIZED.replace(`${STAMP}\n`, ""));
	assert.throws(() => extractMaterial(doc), /no finalize stamp/);
	assert.throws(() => extractMaterial("/nope/plan.md"), /cannot read/);
});

test("a material run fails as material and a cosmetic one passes, under the stub", async () => {
	const { doc } = repo();
	writeFileSync(doc, FINALIZED.replace("Grep before adding a helper.", "Grep for an existing helper before adding one.").replace("one of five periods.", "one of five periods.\n**Acceptance criteria:** an end date does not exist."));
	const judged = await runPack(pack, extractMaterial(doc), {
		apiKey: "k",
		fetch: async (_url, init) => {
			const { state } = JSON.parse(String((init as { body: string }).body)) as { state: { after: string } };
			const noul = /end date/.test(state.after) ? 0.08 : 0.92;
			return new Response(JSON.stringify({ model: pack.model, answers: { cosmetic: { type: "noul", noul } }, usage: { input_tokens: 1, output_tokens: 1 } }), { status: 200, headers: { "content-type": "application/json" } });
		},
	});
	const byLabel = (l: string) => judged.filter((j) => j.label === l).length;
	assert.equal(byLabel("material"), 1);
	assert.equal(judged.filter((j) => j.outcome === "pass").length, 1, "the reworded line is one cosmetic hunk");
	assert.equal(judged.length, 2);
});

test("--help documents material as a stamped-plan validator to run --soft", () => {
	const r = run(["--help"], process.cwd());
	assert.equal(r.code, EXIT.clean);
	assert.match(r.out, /material {3}<doc>/);
	assert.match(r.out, /finalize-stamp\.sh/);
	assert.match(r.out, /--soft/);
});

test("with no key the run hands over, --soft or not, and reports nothing clean", () => {
	const { dir, doc } = repo();
	writeFileSync(doc, FINALIZED.replace("Grep before adding a helper.", "Grep first."));
	for (const extra of [[], ["--soft"]]) {
		const r = run(["material", "plan.md", ...extra], dir);
		assert.equal(r.code, EXIT.handedOver, extra.join(" "));
		assert.match(r.out, /^HANDED OVER: /);
		assert.ok(!/clean/.test(r.out), "nothing is reported clean");
	}
	assert.ok(readFileSync(doc, "utf8").includes("Grep first."), "the run wrote nothing");
});
