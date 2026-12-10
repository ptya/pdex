/**
 * The config beside an answers file, and the conflicts header beside a classifier. A run given
 * --answers reads the config as a run without it does, and a config the run cannot act on stops it
 * before the answers file is read. With a classifier the conflicts header is the first line of
 * stdout, printed before the classifier is asked, on a failed run too; a hand-over prints its line
 * alone. Every run goes through run-cli.ts, so the fetch stub counts any request.
 */
import { test } from "node:test";
import assert from "node:assert/strict";
import { mkdtempSync, readFileSync, realpathSync, rmSync, writeFileSync } from "node:fs";
import { join } from "node:path";
import { tmpdir } from "node:os";
import { pathToFileURL } from "node:url";
import { FAKE, runCli, unchangedProject, writeConfig, type Ran } from "./fixtures/run-cli.ts";
import type { Questions } from "../classifier.ts";
import { EXIT } from "../types.ts";

const KEY = { TYPESAFE_API_KEY: "k" };
const NONE = '{ "classifier": "none" }\n';
const LINE = /^HANDED OVER: \d+ items for an agent to answer are in \S+\.json; write the answers to (\S+\.answers\.json) and run the same command again with --answers \S+\n$/;
const PLAN = join(import.meta.dirname, "fixtures", "plan-recurrence.md");
const HEADER = "9 decisions, 36 pairs\n";
const TYPES = pathToFileURL(join(import.meta.dirname, "..", "types.ts")).href;

interface HandOver {
	questions: Questions;
	items: { id: string; state: unknown }[];
}

interface Project {
	dir: string;
	tmp: string;
}

function project(config?: string): Project {
	const dir = unchangedProject();
	if (config !== undefined) writeConfig(dir, config);
	return { dir, tmp: realpathSync(mkdtempSync(join(tmpdir(), "handover-config-tmp-"))) };
}

function run(p: Project, args: string[], env: Record<string, string> = {}): Ran {
	return runCli(args, { cwd: p.dir, env: { TMPDIR: p.tmp, ...env } });
}

/** The answers file of a citations run, every item answered as the fake classifier would; the config is none while it is written. */
function answered(p: Project): string {
	const config = writeConfig(p.dir, NONE);
	const r = run(p, ["citations", "doc.md"]);
	assert.equal(r.code, EXIT.handedOver, r.err);
	const answers = LINE.exec(r.out)![1]!;
	const doc = JSON.parse(readFileSync(answers.replace(/\.answers\.json$/, ".json"), "utf8")) as HandOver;
	const one = (q: Questions[string]) => (q.type === "choice" ? { choice: Object.keys(q.criteria)[0]!, certainty: "certain" } : { value: true, certainty: "certain" });
	writeFileSync(answers, JSON.stringify({ answers: Object.fromEntries(doc.items.map(({ id }) => [id, Object.fromEntries(Object.entries(doc.questions).map(([qid, q]) => [qid, one(q)]))])) }));
	rmSync(config);
	return answers;
}

const BAD_CONFIGS: [string, string, number][] = [
	["a classifier no adapter is named", '{ "classifier": "bogus" }\n', EXIT.configStops],
	["a classifier that is not a string", '{ "classifier": 7 }\n', EXIT.configStops],
	["a config that does not parse", "{ not json\n", EXIT.inputUnreadable],
	["a config that is not one object", "[]\n", EXIT.inputUnreadable],
];

for (const [what, config, code] of BAD_CONFIGS) {
	test(`--answers: ${what} stops the run as it does without --answers, before the answers file is read`, () => {
		const p = project();
		const answers = answered(p);
		writeConfig(p.dir, config);
		const without = run(p, ["citations", "doc.md"], KEY);
		assert.equal(without.code, code, without.err);
		const withFile = run(p, ["citations", "doc.md", "--answers", answers], KEY);
		assert.deepEqual([withFile.code, withFile.err, withFile.out], [without.code, without.err, without.out]);
		assert.deepEqual(withFile.requests, []);
		rmSync(answers);
		const noFile = run(p, ["citations", "doc.md", "--answers", answers], KEY);
		assert.deepEqual([noFile.code, noFile.err], [without.code, without.err], "the config is read before the answers file");
	});
}

test("--answers: a config set to none or typesafe, or none at all, lets the answers judge; nothing is sent", () => {
	const p = project();
	const answers = answered(p);
	const runs: [string, string | undefined, Record<string, string>][] = [
		["none", NONE, KEY],
		["typesafe with its key", '{ "classifier": "typesafe" }\n', KEY],
		["no config, the variable naming the fake", undefined, { PDEX_CLASSIFIER: FAKE, FAKE_CLASSIFIER_CHOICE: "contradicted" }],
	];
	const outs = runs.map(([what, config, env]) => {
		if (config !== undefined) writeConfig(p.dir, config);
		else rmSync(writeConfig(p.dir, ""));
		const r = run(p, ["citations", "doc.md", "--answers", answers, "--no-cache"], env);
		assert.equal(r.code, EXIT.controlsMissed, `${what}: ${r.err}${r.out}`);
		assert.deepEqual(r.requests, [], what);
		assert.equal(r.err, "", what);
		return r.out;
	});
	assert.equal(new Set(outs).size, 1, "the answers win over any classifier");
	assert.doesNotMatch(outs[0]!, /contradicted/);
});

/** A classifier module whose `ask` runs `body`. */
function adapterModule(body: string): string {
	const file = join(mkdtempSync(join(tmpdir(), "handover-config-adapter-")), "adapter.ts");
	writeFileSync(
		file,
		`import { EXIT, ExitError } from ${JSON.stringify(TYPES)};\nvoid EXIT; void ExitError;\nexport const adapter = { missing: "nothing", create: () => ({ ask: async (states: unknown[], questions: Record<string, { type: string; criteria?: Record<string, string> }>) => { ${body} } }) };\n`,
	);
	return file;
}

const FAKE_ANSWERS = `return states.map(() => Object.fromEntries(Object.entries(questions).map(([id, q]) => [id, q.type === "noul" ? { type: "noul", noul: 1 } : { type: q.type }])));`;

test("conflicts with a classifier: a malformed answer exits 6 with the header on stdout", () => {
	const p = project();
	const r = run(p, ["conflicts", PLAN], { PDEX_CLASSIFIER: adapterModule("return [];") });
	assert.equal(r.code, EXIT.badPack, r.err);
	assert.equal(r.out, HEADER);
	const json = run(p, ["conflicts", PLAN, "--json"], { PDEX_CLASSIFIER: adapterModule("return [];") });
	assert.deepEqual([json.code, json.out], [EXIT.badPack, ""], "--json prints no header");
});

const FAILING: [string, string, string][] = [
	["a rejected key", `throw new ExitError(EXIT.noApiKey, "the key was rejected");`, "KEY REJECTED: the key was rejected"],
	["an unreachable classifier", `throw new ExitError(EXIT.apiFailed, "connection refused");`, "CLASSIFIER UNREACHABLE: connection refused"],
	["an unexpected error", `throw new TypeError("states.map is not a function");`, "CLASSIFIER ERROR: states.map is not a function"],
];

for (const [what, body, failure] of FAILING) {
	test(`conflicts with a classifier: ${what} hands over, the header, the failure and the hand-over line on stdout`, () => {
		const p = project();
		const r = run(p, ["conflicts", PLAN], { PDEX_CLASSIFIER: adapterModule(body) });
		assert.equal(r.code, EXIT.handedOver, r.err);
		assert.ok(r.out.startsWith(`${HEADER}${failure}\n`), r.out);
		assert.match(r.out.slice(`${HEADER}${failure}\n`.length), LINE);
		const json = run(p, ["conflicts", PLAN, "--json"], { PDEX_CLASSIFIER: adapterModule(body) });
		assert.deepEqual([json.code, json.out], [EXIT.handedOver, ""], "--json prints no header");
		assert.ok(json.err.startsWith(`${failure}\n`), json.err);
	});
}

for (const [what, config, code] of BAD_CONFIGS) {
	test(`conflicts: ${what} exits ${code} with the header on stdout`, () => {
		const r = run(project(config), ["conflicts", PLAN], KEY);
		assert.equal(r.code, code, r.err);
		assert.equal(r.out, HEADER);
	});
}

test("conflicts with a classifier: the header prints before the classifier is asked, and once", () => {
	const r = run(project(), ["conflicts", PLAN], { PDEX_CLASSIFIER: adapterModule(`process.stdout.write("ASKED\\n"); ${FAKE_ANSWERS}`) });
	assert.equal(r.code, EXIT.controlsMissed, `every pair answered compatible misses the conflict controls: ${r.err}`);
	assert.ok(r.out.startsWith(`${HEADER}ASKED\n`), r.out);
	assert.equal(r.out.split(HEADER).length, 2, r.out);
});

test("conflicts with an answers file: the report opens with the header; a bad answers file prints nothing on stdout", () => {
	const p = project(NONE);
	const h = run(p, ["conflicts", PLAN]);
	const answers = LINE.exec(h.out)![1]!;
	const doc = JSON.parse(readFileSync(answers.replace(/\.answers\.json$/, ".json"), "utf8")) as HandOver;
	writeFileSync(answers, JSON.stringify({ answers: Object.fromEntries(doc.items.map(({ id }) => [id, { compatible: { value: true, certainty: "certain" } }])) }));
	const good = run(p, ["conflicts", PLAN, "--answers", answers]);
	assert.equal(good.code, EXIT.controlsMissed, good.err);
	assert.ok(good.out.startsWith(HEADER), good.out);
	assert.equal(good.out.split(HEADER).length, 2, good.out);
	const absent = run(p, ["conflicts", PLAN, "--answers", join(p.dir, "absent.answers.json")]);
	assert.equal(absent.code, EXIT.badAnswers, absent.err);
	assert.equal(absent.out, "");
	writeFileSync(answers, JSON.stringify({ answers: {} }));
	const lacking = run(p, ["conflicts", PLAN, "--answers", answers]);
	assert.equal(lacking.code, EXIT.badAnswers, lacking.err);
	assert.equal(lacking.out, "");
});

test("conflicts with no classifier: stdout holds only the hand-over line, --soft or not", () => {
	for (const [config, env, extra] of [
		[NONE, KEY, []],
		[NONE, {}, ["--soft"]],
		[undefined, {}, []],
	] as [string | undefined, Record<string, string>, string[]][]) {
		const r = run(project(config), ["conflicts", PLAN, ...extra], env);
		assert.equal(r.code, EXIT.handedOver, r.err);
		assert.match(r.out, LINE);
	}
});
