/**
 * The hand-over: a run no classifier answers writes its questions to a file for an agent, and a
 * run given the agent's answers file judges them as a classifier's. Every run goes through
 * run-cli.ts, so the fetch stub counts any request. TMPDIR is a fresh folder per project, so the
 * hand-over file of each run is found there.
 */
import { test } from "node:test";
import assert from "node:assert/strict";
import { execFileSync } from "node:child_process";
import { cpSync, existsSync, mkdirSync, mkdtempSync, readFileSync, readdirSync, realpathSync, rmSync, writeFileSync } from "node:fs";
import { join } from "node:path";
import { tmpdir } from "node:os";
import { isDeepStrictEqual } from "node:util";
import { FAKE, runCli, unchangedProject, writeConfig, type Ran } from "./fixtures/run-cli.ts";
import { loadControls, loadPack, packNames } from "../cli.ts";
import { handOverClassifier, handOverPaths, itemId } from "../handover.ts";
import type { Questions } from "../classifier.ts";
import type { Control, Pack } from "../types.ts";
import { EXIT } from "../types.ts";

const FIXTURES = join(import.meta.dirname, "fixtures");
const PLAN = join(FIXTURES, "plan-recurrence.md");
const KEY = { TYPESAFE_API_KEY: "k" };
const NONE = '{ "classifier": "none" }\n';
const LINE = /^HANDED OVER: (\d+) items for an agent to answer are in (\S+\.json); write the answers to (\S+\.answers\.json) and run the same command again with --answers (\S+)\n$/;
/** The fake's choice is at 0.99, which certain reads as; its noul is set to the same. */
const FAKE_ENV = { CORE_WORKFLOW_CLASSIFIER: FAKE, FAKE_CLASSIFIER_NOUL: "0.99" };

const STAMPED = ["# Plan: recurrence", "> Finalized 2026-09-10, checksum 123456-789", "", "### C-1: Series service", "", "**Acceptance criteria:** a series has a start date.", ""].join("\n");

/** Per pack: the arguments after the validator's name, with the input written into project `p`. */
const INPUTS: Record<string, (p: string) => string[]> = {
	citations: () => ["doc.md"],
	specs: (p) => {
		writeFileSync(join(p, "spec.md"), ["## Tasks", "### C-1: One", "**Acceptance criteria:** the page feels faster.", "**Verification:** look at it.", ""].join("\n"));
		return ["spec.md"];
	},
	ownership: () => ["choices.json"],
	comments: (p) => {
		writeFileSync(join(p, "d.diff"), "--- a/src/app.ts\n+++ b/src/app.ts\n@@ -1,2 +1,3 @@\n export function total(items: number[]): number {\n+\t// Sums the items.\n \treturn items.reduce((a, b) => a + b, 0);\n");
		return ["--diff", "d.diff"];
	},
	findings: (p) => {
		// A copy: from inside the plugin the --root folder would find this repository's config.
		cpSync(join(FIXTURES, "findings-cross"), join(p, "cross"), { recursive: true });
		writeFileSync(join(p, "empty.diff"), "");
		return ["cross/findings.json", "--root", "cross", "--diff", "empty.diff"];
	},
	restatement: (p) => {
		writeFileSync(join(p, "project.md"), "# Pack\n\nOld rule.\n");
		writeFileSync(join(p, "rendered.md"), "# Pack\n\nOld rule.\n\nNew rule.\n");
		return ["project.md", "--rendered", "rendered.md"];
	},
	provenance: () => [PLAN],
	conflicts: () => [PLAN],
	gaps: (p) => {
		// The fixture's own gaps are the pack's controls, so one more gap is added.
		writeFileSync(join(p, "gaps.md"), `${readFileSync(PLAN, "utf8").trimEnd()}\n- G4: Whether a series shows in the calendar export.\n`);
		return ["gaps.md"];
	},
	narration: () => [join(FIXTURES, "prompt-sample.md")],
	history: () => [join(FIXTURES, "dev-doc-sample.md")],
	material: (p) => {
		const git = (...args: string[]) => execFileSync("git", ["-C", p, "-c", "user.email=t@localhost", "-c", "user.name=t", "-c", "commit.gpgsign=false", ...args], { stdio: "ignore" });
		writeFileSync(join(p, "stamped.md"), STAMPED);
		git("init", "-q");
		git("add", "stamped.md");
		git("commit", "-q", "-m", "finalized");
		writeFileSync(join(p, "stamped.md"), STAMPED.replace("a start date.", "a start date and an end date."));
		return ["stamped.md"];
	},
	dispositions: () => [join(FIXTURES, "stories-respec.md")],
};

type Answers = Record<string, Record<string, unknown>>;
interface HandOver {
	instructions: string;
	questions: Questions;
	items: { id: string; state: unknown }[];
	answers_file: { shape: unknown; certainty: Record<string, string> };
}

interface Project {
	dir: string;
	args: string[];
	tmp: string;
}

function project(id: string, config?: string): Project {
	const dir = unchangedProject();
	if (config) writeConfig(dir, config);
	return { dir, args: [id, ...INPUTS[id]!(dir)], tmp: realpathSync(mkdtempSync(join(tmpdir(), "handover-tmp-"))) };
}

function run(p: Project, extra: string[], env: Record<string, string> = {}, cache?: string): Ran & { outFile: string | null } {
	const out = join(p.dir, "out.json");
	rmSync(out, { force: true });
	const ran = runCli([...p.args, "--out", "out.json", ...extra], { cwd: p.dir, env: { TMPDIR: p.tmp, ...env }, ...(cache ? { cache } : {}) });
	return { ...ran, outFile: existsSync(out) ? readFileSync(out, "utf8") : null };
}

/** A run with no classifier: the line parsed, and the hand-over file it names. */
function handOver(p: Project, extra: string[] = [], env: Record<string, string> = {}, cache?: string) {
	const ran = run(p, extra, env, cache);
	assert.equal(ran.code, EXIT.handedOver, `${p.args.join(" ")}: ${ran.err}${ran.out}`);
	const m = LINE.exec(ran.out);
	assert.ok(m, ran.out);
	const [, n, file, answers, again] = m;
	return { ran, n: Number(n), file: file!, answers: answers!, again: again!, doc: JSON.parse(readFileSync(file!, "utf8")) as HandOver };
}

const isControl = (controls: Control[], state: unknown) => controls.find((c) => isDeepStrictEqual(c.state, state));

/** Every item answered `pick(question, control or undefined)`. */
function answersFor(doc: HandOver, controls: Control[], pick: (q: Questions[string], c: Control | undefined) => Record<string, unknown>): Answers {
	return Object.fromEntries(
		doc.items.map(({ id, state }) => [id, Object.fromEntries(Object.entries(doc.questions).map(([qid, q]) => [qid, pick(q, isControl(controls, state))]))]),
	);
}

/** The fake classifier's answer, as certainty words. */
const fakeAnswer = (q: Questions[string]) =>
	q.type === "choice" ? { choice: Object.keys(q.criteria)[0]!, certainty: "certain" } : { value: true, certainty: "certain" };

/** An answer a control does not expect; the fake's for every other item. */
function missing(pack: Pack) {
	return (q: Questions[string], c: Control | undefined): Record<string, unknown> => {
		if (!c) return fakeAnswer(q);
		if (q.type === "noul") return { value: c.expect !== "pass", certainty: "certain" };
		const v = pack.verdict;
		if (v.kind !== "choice" || q.type !== "choice") throw new Error(`${pack.id}: a choice question outside a choice pack`);
		return { choice: Object.keys(q.criteria).find((k) => v.map[k] !== c.expect)!, certainty: "certain" };
	};
}

function writeAnswers(_p: Project, file: string, body: unknown): void {
	writeFileSync(file, typeof body === "string" ? body : JSON.stringify(body));
}

test("the per-pack inputs cover every pack", () => {
	assert.deepEqual(Object.keys(INPUTS).sort(), packNames());
	assert.equal(packNames().length, 13);
});

for (const id of packNames()) {
	const pack = loadPack(id);
	const controls = loadControls(id);

	for (const [what, env, config, extra] of [
		["no key", {}, undefined, []],
		["no key, --soft", {}, undefined, ["--soft"]],
		["a config set to none", KEY, NONE, []],
		["a config set to none, --soft", KEY, NONE, ["--soft"]],
	] as const) {
		test(`${id}, ${what}: the hand-over holds the questions, the items and the controls; one line, exit 9, nothing sent or written`, () => {
			const p = project(id, config);
			const h = handOver(p, [...extra], env);
			assert.equal(h.ran.err, "");
			assert.deepEqual(h.ran.requests, []);
			assert.deepEqual(h.ran.cache, {});
			assert.equal(h.ran.outFile, null);
			assert.equal(h.answers, h.file.replace(/\.json$/, ".answers.json"));
			assert.equal(h.again, h.answers);
			assert.ok(h.file.startsWith(join(p.tmp, "core-workflow-handover", `${id}-`)), h.file);
			assert.deepEqual(Object.keys(h.doc).sort(), ["answers_file", "instructions", "items", "questions"]);
			assert.deepEqual(h.doc.questions, pack.questions);
			assert.equal(h.doc.items.length, h.n);
			const ids = h.doc.items.map((i) => i.id);
			assert.deepEqual(ids, [...new Set(ids)].sort());
			for (const i of h.doc.items) assert.equal(i.id, itemId(pack.questions, i.state));
			for (const c of controls) assert.ok(h.doc.items.some((i) => isDeepStrictEqual(i.state, c.state)), `control ${c.id}`);
			assert.ok(h.doc.items.length > controls.length, "the input gives at least one item of its own");
			assert.deepEqual(Object.keys(h.doc.answers_file.certainty), ["certain", "probable", "uncertain"]);
			assert.equal(handOver(p, [...extra], env).file, h.file, "the same run names the same file");
		});
	}

	test(`${id}, --json: the line goes to stderr, stdout stays empty`, () => {
		const p = project(id);
		const r = run(p, ["--json"]);
		assert.equal(r.code, EXIT.handedOver, r.err);
		assert.equal(r.out, "");
		assert.match(r.err, LINE);
		assert.equal(r.outFile, null);
	});

	test(`${id}: answers equal to the fake classifier's give its report, --json and --out, and its exit; nothing sent or kept`, () => {
		const p = project(id);
		const h = handOver(p);
		writeAnswers(p, h.answers, { answers: answersFor(h.doc, controls, fakeAnswer) });
		for (const extra of [[], ["--json"]]) {
			const viaFile = run(p, ["--answers", h.answers, ...extra], KEY);
			const viaFake = run(p, extra, FAKE_ENV);
			assert.deepEqual(viaFile.requests, []);
			assert.deepEqual(viaFile.cache, {});
			assert.ok(viaFile.code === EXIT.clean || viaFile.code === EXIT.findings || viaFile.code === EXIT.controlsMissed, `exit ${viaFile.code}: ${viaFile.err}`);
			assert.deepEqual(
				{ code: viaFile.code, out: viaFile.out, err: viaFile.err, outFile: viaFile.outFile },
				{ code: viaFake.code, out: viaFake.out, err: viaFake.err, outFile: viaFake.outFile },
			);
			if (extra.length > 0) assert.equal(JSON.parse(viaFile.out).pack, id);
		}
	});

	if (controls.length > 0)
		test(`${id}: answers that miss the controls exit 7, the verdicts withheld`, () => {
			const p = project(id);
			const h = handOver(p);
			writeAnswers(p, h.answers, { answers: answersFor(h.doc, controls, missing(pack)) });
			const r = run(p, ["--answers", h.answers]);
			assert.equal(r.code, EXIT.controlsMissed, r.err);
			assert.match(r.out, /CONTROLS MISSED/);
			for (const c of controls) assert.ok(r.out.includes(`  ${c.id}  expected ${c.expect}, got `), c.id);
		});

	test(`${id}: an answers file that lacks an item exits 10 and names it`, () => {
		const p = project(id);
		const h = handOver(p);
		const answers = answersFor(h.doc, controls, fakeAnswer);
		const first = h.doc.items[0]!.id;
		delete answers[first];
		writeAnswers(p, h.answers, { answers });
		const r = run(p, ["--answers", h.answers]);
		assert.equal(r.code, EXIT.badAnswers, r.err);
		assert.ok(r.err.startsWith(`validate: answers file ${h.answers}: lacks item ${first}`), r.err);
		assert.equal(r.out, "");
		assert.equal(r.outFile, null);
	});
}

test("citations: each misshaped answers file exits 10 and names the item or the file; nothing is sent, kept or written", () => {
	const p = project("citations");
	const h = handOver(p);
	const controls = loadControls("citations");
	const good = answersFor(h.doc, controls, fakeAnswer);
	const second = h.doc.items[1]!.id;
	const at = `item ${second}: question verdict: `;
	const cases: [string, unknown, string][] = [
		["an unknown item", { answers: { ...good, "0123456789ab": good[second] } }, "holds item 0123456789ab, which this run did not ask"],
		["a choice the question has not", { answers: { ...good, [second]: { verdict: { choice: "maybe", certainty: "certain" } } } }, `${at}choice "maybe" is not one of verified, unsupported, contradicted`],
		["an unknown certainty", { answers: { ...good, [second]: { verdict: { choice: "verified", certainty: "sure" } } } }, `${at}certainty "sure" is not one of certain, probable, uncertain`],
		["no certainty", { answers: { ...good, [second]: { verdict: { choice: "verified" } } } }, `${at}needs exactly the keys choice, certainty`],
		["an extra key", { answers: { ...good, [second]: { verdict: { choice: "verified", certainty: "certain", reason: "x" } } } }, `${at}needs exactly the keys choice, certainty`],
		["a question left out", { answers: { ...good, [second]: {} } }, `item ${second}: needs exactly one answer per question: verdict`],
		["an answer that is not an object", { answers: { ...good, [second]: "verified" } }, `item ${second}: needs exactly one answer per question: verdict`],
		["not JSON", "{", "is not JSON"],
		["no answers object", { verdicts: good }, 'holds no "answers" object'],
		["a key beside answers", { answers: good, note: "x" }, 'holds no "answers" object as its only key'],
	];
	for (const [what, body, message] of cases) {
		writeAnswers(p, h.answers, body);
		const r = run(p, ["--answers", h.answers]);
		assert.equal(r.code, EXIT.badAnswers, `${what}: ${r.err}`);
		assert.ok(r.err.startsWith(`validate: answers file ${h.answers}: `), what);
		assert.ok(r.err.includes(message), `${what}: ${r.err}`);
		assert.deepEqual(r.requests, [], what);
		assert.deepEqual(r.cache, {}, what);
		assert.equal(r.outFile, null, what);
	}
	rmSync(h.answers);
	const absent = run(p, ["--answers", h.answers]);
	assert.equal(absent.code, EXIT.badAnswers);
	assert.ok(absent.err.startsWith(`validate: answers file ${h.answers}: cannot be read`), absent.err);
});

test("a noul answer that is not true or false exits 10 and names the item", () => {
	const p = project("conflicts");
	const h = handOver(p);
	const answers = answersFor(h.doc, loadControls("conflicts"), fakeAnswer);
	const first = h.doc.items[0]!.id;
	answers[first] = { compatible: { value: "yes", certainty: "certain" } };
	writeAnswers(p, h.answers, { answers });
	const r = run(p, ["--answers", h.answers]);
	assert.equal(r.code, EXIT.badAnswers, r.err);
	assert.ok(r.err.includes(`item ${first}: question compatible: value "yes" is not true or false`), r.err);
});

test("an answered run reads the kept answers and keeps none: the hand-over lists only what the cache lacks", () => {
	const p = { ...project("citations"), args: ["citations", "doc3.md"] };
	writeFileSync(join(p.dir, "doc3.md"), "Summed at `src/app.ts:2`.\nClosed at `src/app.ts:3`.\n");
	const cache = mkdtempSync(join(tmpdir(), "handover-cache-"));
	// Kept under the default adapter's model, which the runs without a key select.
	const warm = runCli(["citations", "doc.md"], { cwd: p.dir, cache, env: { PERPLEXITY_API_KEY: "k" } }).cache;
	const h = handOver(p, [], {}, cache);
	assert.equal(h.n, 1, "src/app.ts:2 and the controls come from the cache");
	writeAnswers(p, h.answers, { answers: answersFor(h.doc, [], fakeAnswer) });
	const r = run(p, ["--answers", h.answers], {}, cache);
	assert.equal(r.code, EXIT.controlsMissed, r.err);
	assert.match(r.out, /2 of this run's items withheld/);
	assert.deepEqual(r.cache, warm);
});

test("a question the hand-over cannot carry stops with the bad-pack exit before anything is written", async () => {
	const dir = realpathSync(mkdtempSync(join(tmpdir(), "handover-score-")));
	const paths = { file: join(dir, "h.json"), answers: join(dir, "h.answers.json") };
	const questions = { s: { type: "score", instructions: "x", criteria: ["a"] } } as unknown as Questions;
	await assert.rejects(handOverClassifier(paths).ask([1], questions), (e: { code: number }) => e.code === EXIT.badPack);
	assert.deepEqual(readdirSync(dir), []);
});

test("a hand-over removes an answers file left at its path; an --answers run and a classifier run leave it", () => {
	const p = project("citations");
	const h = handOver(p);
	const body = JSON.stringify({ answers: answersFor(h.doc, loadControls("citations"), fakeAnswer) });
	writeAnswers(p, h.answers, body);
	for (const [what, extra, env] of [
		["an --answers run", ["--answers", h.answers], KEY],
		["a classifier run", [], FAKE_ENV],
	] as const) {
		const r = run(p, [...extra], env);
		assert.notEqual(r.code, EXIT.handedOver, `${what}: ${r.err}`);
		assert.equal(readFileSync(h.answers, "utf8"), body, what);
	}
	const again = handOver(p);
	assert.equal(again.answers, h.answers);
	assert.ok(!existsSync(h.answers), "the hand-over left the answers file");
});

test("an answers path the hand-over cannot remove stops with the exit of an unwritable hand-over, naming it", async () => {
	const dir = realpathSync(mkdtempSync(join(tmpdir(), "handover-rm-")));
	const paths = { file: join(dir, "h.json"), answers: join(dir, "h.answers.json") };
	mkdirSync(paths.answers);
	writeFileSync(join(paths.answers, "x"), "");
	await assert.rejects(
		handOverClassifier(paths).ask(["a"], loadPack("citations").questions),
		(e: { code: number; message: string }) => e.code === EXIT.inputUnreadable && e.message.startsWith(`cannot remove the answers file ${paths.answers}: `),
	);
	assert.deepEqual(readdirSync(dir), ["h.answers.json"]);
});

test("the hand-over path: under the temp folder, the same for the same run, another for another validator or input", () => {
	const a = handOverPaths("citations", ["/x/doc.md", "/x"]);
	assert.deepEqual(handOverPaths("citations", ["/x/doc.md", "/x"]), a);
	assert.match(a.file, new RegExp(`^${join(tmpdir(), "core-workflow-handover", "citations-").replace(/[.*+?^${}()|[\]\\]/g, "\\$&")}[0-9a-f]{12}\\.json$`));
	assert.equal(a.answers, a.file.replace(/\.json$/, ".answers.json"));
	assert.notEqual(handOverPaths("history", ["/x/doc.md", "/x"]).file.slice(-17), a.file.slice(-17));
	assert.notEqual(handOverPaths("citations", ["/x/other.md", "/x"]).file, a.file);
});

test("the two exit codes are 9 and 10, each its own, and 8 is gone", () => {
	assert.equal(EXIT.handedOver, 9);
	assert.equal(EXIT.badAnswers, 10);
	assert.ok(!Object.values(EXIT).includes(8 as never));
	assert.equal(new Set(Object.values(EXIT)).size, Object.keys(EXIT).length);
});

test("--answers needs a path; --questions is no option", () => {
	const p = project("citations");
	assert.equal(run(p, ["--answers"]).code, EXIT.usage);
	assert.equal(run(p, ["--questions", "q.json"]).code, EXIT.usage);
});

test("an item's id is stable and changes with the questions, so a stale answers file stops", () => {
	const pack = loadPack("citations");
	const state = { claim: "c", cited_location: "f:1", code: "1: x" };
	assert.match(itemId(pack.questions, state), /^[0-9a-f]{12}$/);
	assert.equal(itemId(pack.questions, state), itemId(structuredClone(pack.questions), structuredClone(state)));
	assert.notEqual(itemId(pack.questions, state), itemId({ ...pack.questions, other: pack.questions.verdict! }, state));
	assert.notEqual(itemId(pack.questions, state), itemId(pack.questions, { ...state, code: "1: y" }));
});

/** An answer a control expects; `other` for every other item. */
function meeting(pack: Pack, other: (q: Questions[string]) => Record<string, unknown>) {
	return (q: Questions[string], c: Control | undefined): Record<string, unknown> => {
		if (!c) return other(q);
		if (q.type === "noul") return { value: c.expect === "pass", certainty: "certain" };
		const v = pack.verdict;
		if (v.kind !== "choice") throw new Error(`${pack.id}: a choice question outside a choice pack`);
		return { choice: Object.keys(q.criteria).find((k) => v.map[k] === c.expect)!, certainty: "certain" };
	};
}

/** The report of a pack's own item, every control answered as it expects, the item answered `other`. */
function reportWith(id: string, other: (q: Questions[string]) => Record<string, unknown>): string {
	const p = project(id);
	const h = handOver(p);
	writeAnswers(p, h.answers, { answers: answersFor(h.doc, loadControls(id), meeting(loadPack(id), other)) });
	const r = run(p, ["--answers", h.answers]);
	assert.ok(r.code === EXIT.clean || r.code === EXIT.findings, `${id}: exit ${r.code}: ${r.err}${r.out}`);
	return r.out;
}

test("a choice answer: certain and probable clear the citations floor of 0.6, uncertain is handed back", () => {
	const passing = (certainty: string) => (q: Questions[string]) => ({ choice: Object.keys(q.type === "choice" ? q.criteria : {}).find((k) => (loadPack("citations").verdict as { map: Record<string, string> }).map[k] === "pass")!, certainty });
	const certain = reportWith("citations", passing("certain"));
	assert.equal(reportWith("citations", passing("probable")), certain);
	const uncertain = reportWith("citations", passing("uncertain"));
	assert.notEqual(uncertain, certain);
	assert.match(uncertain, /DECIDE/);
	assert.match(uncertain, /at 0\.45 confidence, under the 0\.6 floor/);
	assert.doesNotMatch(certain, /DECIDE/);
});

test("a noul answer: probable reads 0.7 or 0.3, uncertain 0.45 whichever way it leans", () => {
	const answer = (value: boolean, certainty: string) => () => ({ value, certainty });
	const clean = reportWith("conflicts", answer(true, "certain"));
	assert.equal(reportWith("conflicts", answer(true, "probable")), clean, "0.7 meets the 0.5 floor");
	assert.doesNotMatch(clean, /compatible=/);
	for (const [what, other] of [
		["false, probable (0.3)", answer(false, "probable")],
		["true, uncertain (0.45)", answer(true, "uncertain")],
		["false, uncertain (0.45, not 0.55)", answer(false, "uncertain")],
	] as const) assert.match(reportWith("conflicts", other), what.includes("probable") ? /compatible=0\.30 \(needs 0\.5\)/ : /compatible=0\.45 \(needs 0\.5\)/, what);
});
