/**
 * The config's `classifier`: found from the --root folder upward, read, and set against
 * PDEX_CLASSIFIER. Every run goes through run-cli.ts, so the fetch stub answers in place
 * of the service and counts the requests.
 */
import { test } from "node:test";
import assert from "node:assert/strict";
import { execFileSync } from "node:child_process";
import { mkdirSync, mkdtempSync, readFileSync, realpathSync, symlinkSync, writeFileSync } from "node:fs";
import { join } from "node:path";
import { tmpdir } from "node:os";
import { FAKE, UNCHANGED_CASES, runCli, runUnchanged, unchangedProject, writeConfig } from "./fixtures/run-cli.ts";
import { EXIT } from "../types.ts";

const KEY = { TYPESAFE_API_KEY: "k" };
const DECIDER_KEY = { PERPLEXITY_API_KEY: "k" };

/** A project with one choice to classify, and its config holding `config` when given. */
function project(config?: string): { dir: string; doc: string; config: string | null } {
	const dir = realpathSync(mkdtempSync(join(tmpdir(), "classifier-config-")));
	const doc = join(dir, "choices.json");
	writeFileSync(doc, '["Used a Map for the index."]\n');
	return { dir, doc, config: config === undefined ? null : writeConfig(dir, config) };
}

/** The line of a run that hands over the item and the pack's four controls. */
const HANDED = /^HANDED OVER: 5 items for an agent to answer are in \S+; write the answers to \S+ and run the same command again with --answers \S+\n$/;

/** The outcome of a run no classifier answered: the hand-over line alone, nothing sent. */
function assertNone(r: ReturnType<typeof runCli>): void {
	assert.equal(r.code, EXIT.handedOver, r.err);
	assert.match(r.out, HANDED);
	assert.equal(r.err, "");
	assert.deepEqual(r.requests, []);
}

/** The outcome of a run the fake classifier answered: a report, no request, nothing missing. */
function assertFake(r: ReturnType<typeof runCli>): void {
	assert.ok(r.code === EXIT.clean || r.code === EXIT.findings || r.code === EXIT.controlsMissed, `exit ${r.code}: ${r.err}`);
	assert.doesNotMatch(r.out, /HANDED OVER/);
	assert.equal(r.err, "");
	assert.deepEqual(r.requests, []);
	assert.ok(Object.keys(r.cache).length > 0, "the fake's answers are kept");
}

test("a config set to none sends nothing with a key set and hands over: the line, exit 9", () => {
	const p = project('{ "classifier": "none" }\n');
	assertNone(runCli(["ownership", p.doc], { cwd: p.dir, env: KEY }));
	assertNone(runCli(["ownership", p.doc, "--root", p.dir], { cwd: tmpdir(), env: KEY }));
});

test("from a folder two levels below the config, with --root left out and with --root .", () => {
	const p = project('{ "classifier": "none" }\n');
	const deep = join(p.dir, "a", "b");
	mkdirSync(deep, { recursive: true });
	assertNone(runCli(["ownership", p.doc], { cwd: deep, env: KEY }));
	assertNone(runCli(["ownership", p.doc, "--root", "."], { cwd: deep, env: KEY }));
});

test("a config one level and two levels above the --root folder is each found", () => {
	const p = project('{ "classifier": "none" }\n');
	const one = join(p.dir, "a");
	const two = join(one, "b");
	mkdirSync(two, { recursive: true });
	assertNone(runCli(["ownership", p.doc, "--root", one], { cwd: tmpdir(), env: KEY }));
	assertNone(runCli(["ownership", p.doc, "--root", two], { cwd: tmpdir(), env: KEY }));
});

test("a --root that is a symbolic link to a folder inside the project climbs the project's folders", () => {
	const p = project('{ "classifier": "none" }\n');
	const sub = join(p.dir, "a", "b");
	mkdirSync(sub, { recursive: true });
	const link = join(realpathSync(mkdtempSync(join(tmpdir(), "classifier-config-link-"))), "sub");
	symlinkSync(sub, link);
	assertNone(runCli(["ownership", p.doc, "--root", link], { cwd: tmpdir(), env: KEY }));
});

test("a docs.tasks that is not a string beside classifier none does not stop the run", () => {
	const p = project('{ "classifier": "none", "docs": { "tasks": 7 } }\n');
	assertNone(runCli(["ownership", p.doc], { cwd: p.dir, env: KEY }));
});

test("none under --soft hands over too; under --soft --json the line goes to stderr and stdout stays empty", () => {
	const p = project('{ "classifier": "none" }\n');
	assertNone(runCli(["ownership", p.doc, "--soft"], { cwd: p.dir, env: KEY }));
	const json = runCli(["ownership", p.doc, "--soft", "--json"], { cwd: p.dir, env: KEY });
	assert.equal(json.code, EXIT.handedOver);
	assert.equal(json.out, "");
	assert.match(json.err, HANDED);
	assert.deepEqual(json.requests, []);
});

test("none in the config wins over a variable naming the fake classifier, and over an unusable variable", () => {
	const p = project('{ "classifier": "none" }\n');
	assertNone(runCli(["ownership", p.doc], { cwd: p.dir, env: { ...KEY, PDEX_CLASSIFIER: FAKE } }));
	assertNone(runCli(["ownership", p.doc], { cwd: p.dir, env: { ...KEY, PDEX_CLASSIFIER: "Not A Name" } }));
});

test("typesafe in the config wins over a variable naming the fake: the fake is not asked", () => {
	const p = project('{ "classifier": "typesafe" }\n');
	assertNone(runCli(["ownership", p.doc], { cwd: p.dir, env: { PDEX_CLASSIFIER: FAKE } }));
	const keyed = runCli(["ownership", p.doc], { cwd: p.dir, env: { ...KEY, PDEX_CLASSIFIER: FAKE } });
	assert.equal(keyed.err, "");
	assert.equal(keyed.requests.length, 1 + 4, "the item and the pack's four controls go to TypeSafe");
	assert.ok(keyed.requests.every((l) => l.startsWith("POST http://127.0.0.1:9/v1/systemone ")), keyed.requests.join("\n"));
});

for (const [what, config] of [["absent", "{}\n"], ["null", '{ "classifier": null }\n']] as const) {
	test(`a field ${what}: the variable applies, and without it the run is decider's`, () => {
		const p = project(config);
		assertFake(runCli(["ownership", p.doc], { cwd: p.dir, env: { ...KEY, PDEX_CLASSIFIER: FAKE } }));
		assertNone(runCli(["ownership", p.doc], { cwd: p.dir, env: { ...KEY, PDEX_CLASSIFIER: "none" } }));
		const keyed = runCli(["ownership", p.doc], { cwd: p.dir, env: DECIDER_KEY });
		assert.equal(keyed.err, "");
		assert.equal(keyed.requests.length, 1 + 4);
		assert.ok(keyed.requests.every((l) => l.startsWith("POST https://api.perplexity.ai/v1/decisions ")), keyed.requests.join("\n"));
		assertNone(runCli(["ownership", p.doc], { cwd: p.dir, env: KEY }));
		assertNone(runCli(["ownership", p.doc], { cwd: p.dir }));
	});
}

test("PDEX_CLASSIFIER=none with no config selects the none adapter", () => {
	const p = project();
	assertNone(runCli(["ownership", p.doc], { cwd: p.dir, env: { ...KEY, PDEX_CLASSIFIER: "none" } }));
});

const BAD_VALUES: [string, string, number][] = [
	["a name with no adapter", '{ "classifier": "typesaf" }', EXIT.configStops],
	["a number", '{ "classifier": 7 }', EXIT.configStops],
	["an empty string", '{ "classifier": "" }', EXIT.configStops],
	["a module path", '{ "classifier": "./x.ts" }', EXIT.configStops],
	["a boolean", '{ "classifier": true }', EXIT.configStops],
	["a list", '{ "classifier": ["none"] }', EXIT.configStops],
	["an object", '{ "classifier": { "name": "none" } }', EXIT.configStops],
	["an upper-case name", '{ "classifier": "None" }', EXIT.configStops],
	["a config that is not JSON", '{ "classifier": "none", }', EXIT.inputUnreadable],
	["a config that is a JSON list", '[{ "classifier": "none" }]', EXIT.inputUnreadable],
	["a config of two JSON values", '{ "classifier": "none" } {}', EXIT.inputUnreadable],
];

for (const [what, text, code] of BAD_VALUES)
	test(`${what} stops the run with exit ${code}, the config's path on stderr and nothing sent, --soft or not`, () => {
		const p = project(text);
		for (const extra of [[], ["--soft"], ["--soft", "--json"]]) {
			const r = runCli(["ownership", p.doc, ...extra], { cwd: p.dir, env: { ...KEY, PDEX_CLASSIFIER: FAKE } });
			assert.equal(r.code, code, `${extra.join(" ")}: ${r.err}`);
			assert.equal(r.out, "");
			assert.match(r.err, /^validate: [^\n]*\n$/, "one stderr line");
			assert.ok(r.err.includes(p.config!), r.err);
			assert.deepEqual(r.requests, []);
			assert.deepEqual(r.cache, {});
		}
	});

test("a value the config cannot hold is shown with the names it could hold", () => {
	const p = project('{ "classifier": "typesaf" }\n');
	const r = runCli(["ownership", p.doc], { cwd: p.dir });
	assert.equal(r.err, `validate: the config ${p.config} sets classifier to "typesaf"; it can hold decider, none, typesafe or null\n`);
});

test("a config naming no adapter stops a citations run with exit 8, naming the config and the value, --soft or not", () => {
	const p = unchangedProject();
	const config = writeConfig(p, '{ "classifier": "bogus" }\n');
	for (const extra of [[], ["--soft"]]) {
		const r = runCli(["citations", "doc.md", ...extra], { cwd: p, env: DECIDER_KEY });
		assert.equal(EXIT.configStops, 8);
		assert.equal(r.code, 8, r.err);
		assert.equal(r.out, "");
		assert.equal(r.err, `validate: the config ${config} sets classifier to "bogus"; it can hold decider, none, typesafe or null\n`);
		assert.deepEqual(r.requests, []);
	}
});

test("a PDEX_CLASSIFIER naming no adapter keeps exit 64", () => {
	const p = project();
	for (const value of ["Not A Name", "nosuchadapter"]) assert.equal(runCli(["ownership", p.doc], { cwd: p.dir, env: { PDEX_CLASSIFIER: value } }).code, EXIT.usage, value);
});

test("--help lists exit 8: the project config stops this check", () => {
	const help = runCli(["--help"], { cwd: tmpdir() }).out;
	assert.match(help.slice(help.indexOf("\nExit codes\n")), /\n {2}.*\b8 the project config stops this check: fix the config's classifier\b/);
});

test("a lookup that fails stops the run with exit 3, naming the folder and quoting the lookup", () => {
	const p = project();
	const gone = join(p.dir, "gone");
	const r = runCli(["ownership", p.doc, "--root", gone, "--soft"], { cwd: p.dir, env: KEY });
	assert.equal(r.code, EXIT.inputUnreadable);
	assert.equal(r.out, "");
	assert.match(r.err, /^validate: [^\n]*\n$/);
	assert.ok(r.err.includes(JSON.stringify(gone)), r.err);
	assert.match(r.err, /resolve-config\.sh: [^"]*project-root/);
	assert.deepEqual(r.requests, []);
});

test("the nearest config wins over a farther one", () => {
	const outer = project('{ "classifier": "none" }\n');
	const inner = join(outer.dir, "inner");
	mkdirSync(inner);
	writeConfig(inner, "{}\n");
	assertFake(runCli(["ownership", outer.doc], { cwd: inner, env: { ...KEY, PDEX_CLASSIFIER: FAKE } }));

	const far = project("{}\n");
	const near = join(far.dir, "near");
	mkdirSync(near);
	writeConfig(near, '{ "classifier": "none" }\n');
	assertNone(runCli(["ownership", far.doc], { cwd: near, env: { ...KEY, PDEX_CLASSIFIER: FAKE } }));
});

test("a run answered wholly from the cache reads the config: a config that is not JSON stops it with exit 3", () => {
	const p = project("{}\n");
	const cache = mkdtempSync(join(tmpdir(), "classifier-config-cache-"));
	const env = { ...DECIDER_KEY, PDEX_CLASSIFIER: FAKE };
	const first = runCli(["ownership", p.doc], { cwd: p.dir, cache, env });
	// The fake misses one of the pack's controls; a run that skipped the config would exit the same way.
	assert.equal(first.code, EXIT.controlsMissed);
	assert.equal(runCli(["ownership", p.doc], { cwd: p.dir, cache, env }).out, first.out, "every answer is kept");
	writeConfig(p.dir, "not json\n");
	for (const root of [[], ["--root", join(p.dir, "gone")]]) {
		const again = runCli(["ownership", p.doc, ...root], { cwd: p.dir, cache, env });
		assert.equal(again.code, EXIT.inputUnreadable, again.err);
		assert.equal(again.out, "");
		assert.match(again.err, /^validate: [^\n]*\n$/);
		assert.deepEqual(again.requests, []);
	}
	const nothing = join(p.dir, "empty.json");
	writeFileSync(nothing, "[]\n");
	assert.equal(runCli(["ownership", nothing], { cwd: p.dir, env: KEY }).code, EXIT.nothingToCheck);
});

test("from a linked worktree, the personal config in the main checkout is read", () => {
	const main = realpathSync(mkdtempSync(join(tmpdir(), "classifier-config-main-")));
	const git = (...args: string[]) => execFileSync("git", ["-c", "user.name=t", "-c", "user.email=t@localhost", ...args], { cwd: main, stdio: "ignore" });
	git("init", "-q");
	git("commit", "-q", "--allow-empty", "-m", "init");
	const linked = join(main, "..", `${main.split("/").pop()}-linked`);
	git("worktree", "add", "-q", linked);
	writeConfig(main, '{ "classifier": "none" }\n', "personal");
	const doc = join(linked, "choices.json");
	writeFileSync(doc, '["Used a Map for the index."]\n');
	assertNone(runCli(["ownership", doc], { cwd: linked, env: { ...KEY, PDEX_CLASSIFIER: FAKE } }));
});

test("with no config, or a config that sets no value, every recorded run equals the one at ab729c9, but a run with no key hands over", () => {
	type Run = { out: string; outFile: string | null };
	const expected = JSON.parse(readFileSync(join(import.meta.dirname, "fixtures", "unchanged-runs.json"), "utf8")) as Record<string, Run>;
	assert.deepEqual(Object.keys(expected).sort(), UNCHANGED_CASES.map((c) => c.name).sort());
	const handsOver = (name: string) => / no key(, soft)?$/.test(name);
	for (const config of [null, "{}\n", '{ "classifier": null }\n']) {
		const p = unchangedProject();
		if (config !== null) writeConfig(p, config);
		for (const c of UNCHANGED_CASES) {
			const r = runUnchanged(c, p);
			if (!handsOver(c.name)) assert.deepEqual(r, expected[c.name], `${c.name}, config ${config}`);
			else {
				assert.equal(r.code, EXIT.handedOver, c.name);
				assert.match(r.out, /^HANDED OVER: [^\n]*\n$/, c.name);
				assert.deepEqual([r.err, r.requests, r.cache, r.outFile], ["", [], {}, null], c.name);
			}
		}
	}
});

test("--help states the field, the precedence and the walk to the parent folders", () => {
	const help = runCli(["--help"], { cwd: tmpdir() }).out;
	const env = help.slice(help.indexOf("\nEnvironment\n"), help.indexOf("\nExit codes\n"));
	assert.match(env, /\n {2}classifier {2,}/);
	assert.match(env, /wins over PDEX_CLASSIFIER/);
	assert.match(env, /nearest folder above/);
	assert.match(env, /none/);
});

test("adapters/none.ts imports only the Adapter type", () => {
	const src = readFileSync(join(import.meta.dirname, "..", "adapters", "none.ts"), "utf8");
	assert.deepEqual(src.match(/^import .*$/gm), ['import type { Adapter } from "../classifier.ts";']);
});
