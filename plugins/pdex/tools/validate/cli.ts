#!/usr/bin/env node
/** One entry point for every validator. `--help` is the contract; nothing else is. */
import { readFileSync, readdirSync, realpathSync, writeFileSync } from "node:fs";
import { dirname, join, resolve } from "node:path";
import { fileURLToPath } from "node:url";
import { EXIT, ExitError, type Control, type Item, type Judged, type Outcome, type Pack } from "./types.ts";
import { defaultCacheDir } from "./cache.ts";
import { runPack, toExitError, type RunOptions, type RunStats } from "./jev.ts";
import { extractCitations } from "./extract/citations.ts";
import { extractSpecs, whyNoSpecs } from "./extract/specs.ts";
import { extractFindings } from "./extract/findings.ts";
import { addedLines, diffBase, extractComments, readDiff } from "./extract/comments.ts";
import { extractRestatement } from "./extract/restatement.ts";
import { extractConflicts, extractGaps, extractProvenance, pairCount, parsePlan } from "./extract/decisions.ts";
import { extractChoices } from "./extract/choices.ts";
import { extractSentences } from "./extract/sentences.ts";
import { extractMaterial } from "./extract/material.ts";
import { extractDispositions } from "./extract/dispositions.ts";
import { answersClassifier, handOverClassifier, handOverPaths } from "./handover.ts";

const HERE = dirname(fileURLToPath(import.meta.url));
const PACKS = join(HERE, "packs");
const CONTROLS = join(HERE, "controls");

export function packNames(): string[] {
	return readdirSync(PACKS)
		.filter((f) => f.endsWith(".json"))
		.map((f) => f.replace(/\.json$/, ""))
		.sort();
}

export function loadPack(id: string): Pack {
	try {
		return JSON.parse(readFileSync(join(PACKS, `${id}.json`), "utf8")) as Pack;
	} catch (e) {
		throw new ExitError(EXIT.badPack, `cannot load pack "${id}": ${(e as Error).message}`);
	}
}

const EXPECTABLE: readonly Outcome[] = ["pass", "fail", "review"];

/** A pack's controls, from `controls/<id>.json`; a pack without that file has none. */
export function loadControls(id: string, dir = CONTROLS): Control[] {
	const file = join(dir, `${id}.json`);
	let text: string;
	try {
		text = readFileSync(file, "utf8");
	} catch (e) {
		if ((e as NodeJS.ErrnoException).code === "ENOENT") return [];
		throw new ExitError(EXIT.badPack, `cannot read controls ${file}: ${(e as Error).message}`);
	}
	const bad = (why: string) => new ExitError(EXIT.badPack, `controls ${file}: ${why}`);
	let data: unknown;
	try {
		data = JSON.parse(text);
	} catch (e) {
		throw bad(`not JSON: ${(e as Error).message}`);
	}
	const items = (data as { items?: unknown } | null)?.items;
	if (!Array.isArray(items)) throw bad("no items array");
	const seen = new Set<string>();
	return items.map((raw: unknown, n): Control => {
		const c = raw as Partial<Control> | null;
		if (!c || typeof c !== "object") throw bad(`item ${n} is not an object`);
		if (typeof c.id !== "string" || !c.id) throw bad(`item ${n} has no id`);
		if (!("state" in c)) throw bad(`item "${c.id}" has no state`);
		if (!EXPECTABLE.includes(c.expect as Outcome))
			throw bad(`item "${c.id}" expects ${JSON.stringify(c.expect)}, not pass, fail or review`);
		if (seen.has(c.id)) throw bad(`item id "${c.id}" appears twice`);
		seen.add(c.id);
		return { id: c.id, state: c.state, expect: c.expect as Outcome };
	});
}

const USAGE = `pdex validate — classifier-backed checks on what an agent just produced.

  node cli.ts <validator> <input> [options]

Validators
  citations <doc>     every file:line the document cites, against the source there. A claim
                      written as the change a plan will make ("X at file:line gains Y") reads as a
                      statement about the source, which cannot carry it: cite what is there now
  specs     <doc>     each task spec: acceptance machine-checkable, verification runnable
  comments  [--diff | --range]  comments the change ADDED, against the code they sit above
  findings  <json> [--diff | --range]  each review finding, against the code it accuses. A
                      finding that cites a line the change did not add is marked "outside the
                      diff": the defect was there before, or the change broke a caller it
                      never touched — its Why says which
  restatement <pack>  --rendered <file>: template text the project's pack does not already
                      carry. Run it --soft; an unjudged run is simply put to the user.
  provenance <doc>    each Dn in the plan's Decision log, against the An it cites from the
                      Interview record: recorded, extrapolated or contradicted
  conflicts  <doc>    every pair of Dn: can both hold at once? A conflict is the owner's
                      to settle, so it lands under DECIDE
  gaps       <doc>    each Gn in Gap candidates: settled by a Dn, or outside the Goal and
                      Non-goals — otherwise it was never asked
  ownership  <json>   each choice an agent settled without asking, as a JSON list of strings
                      or {choice, where}: the owner's call (ask them) or an engineer's
  narration  <md>     each sentence of a skill's prose: tells the agent what to do, or
                      explains why — a why is rationale a runtime prompt should not carry
  history    <md>     each sentence of a developer document: states the system as it is,
                      or recounts an event — history belongs in commit messages
  material   <doc>    each run a stamped plan gained or lost since finalize-stamp.sh stamped
                      it, against the finalized text in git: changes what an implementer
                      builds, or cosmetic. Ticks, a "start now" column and a Frontier line are
                      ledger status, decided cosmetic without the model. Run it --soft; an
                      unjudged change reads as material
  dispositions <doc>  each row of a stories document's Dispositions table — a shipped
                      behavior re-affirmed, changed or removed — against the Dn it cites

Options
  --root <dir>        project root citations resolve against (default: cwd)
  --diff <file>       read a unified diff from a file instead of running git diff HEAD
  --range <a>..<b>    comments and findings: read git diff <a>...<b> instead of the working tree
  --rendered <file>   freshly rendered template to compare the project's pack against
  --soft              when a control misses, report each item not settled by code or a kept
                      answer unverified instead of withholding every verdict with exit 7. Only
                      for a check whose caller has a correct answer without it. A run with no
                      classifier, a rejected key, an unreachable classifier or a classifier error
                      hands over under --soft too
  --concurrency <n>   requests in flight (default 8)
  --json              emit the report as JSON instead of text
  --out <file>        also write the report as JSON to <file>; stdout keeps the text report
  --no-cache          ask the model about every item. By default an item whose text, questions
                      and model are unchanged reuses its earlier answer, so a re-run costs only
                      what changed and gives an unchanged item the same verdict
  --answers <file>    take the answers from <file>, written to the shape the hand-over file
                      states, in place of a classifier: nothing is sent, kept answers are
                      reused and none is kept. The rest of the run is a classifier's: floors,
                      FIX and DECIDE, controls, --json, --out and the exit codes. A missing,
                      unknown or misshaped item, or a file that is missing or not JSON, stops
                      the run with exit 10 and names the item or the file

Hand-over
  A run with no classifier (classifier none, or the adapter lacks its key) asks nothing. When an
  item needs the classifier, it writes every question the run would have sent to one JSON file
  under the temp folder, in pdex-handover/, named from the validator and its input, so
  the same run names the same file. The file states the questions, the items, the answers file's
  shape and the certainty words: certain, probable and uncertain, read as 0.99, 0.7 and 0.45.
  The run prints one line and exits 9, --soft or not:
    HANDED OVER: <n> items for an agent to answer are in <file>; write the answers to <answers>
    and run the same command again with --answers <answers>
  <answers> is <file> with .answers.json in place of .json. An answers file already at <answers> is
  removed before <file> is written, so the next --answers run reads only new answers; one that
  cannot be removed stops the run with exit 3. The line goes to stdout, or to
  stderr under --json, where stdout stays empty. Nothing else is printed but the conflicts
  warning on stderr that a run past 40 decisions will be slow, and --out is not written. A pack
  question the file cannot carry stops the run with exit 6.
  A classifier that rejects its key, that gives no answer after its retries, whose service
  answers with another error or a reply that is not JSON, or that throws an error of its own
  hands over the same way, --soft or not: an item code or a kept answer
  settles keeps its answer, and an answer the classifier gave before it failed is kept
  and its item is not handed over. Above the HANDED OVER line, on the same stream, the run prints
  one line naming the failure, and a conflicts run its header before that:
    KEY REJECTED: <the service's message, naming the key variable>
    CLASSIFIER UNREACHABLE: <the last failure: no connection, a time-out, 408, 429 or a 5xx
      other than 501 and 505>
    CLASSIFIER ERROR: <the service's other error, the reply that is not JSON, or the error thrown>
  Nothing records the failure: the next run asks the classifier again

Controls
  A control is a known item whose verdict the pack is calibrated to give. Every run judges the
  pack's controls beside its own items. When one misses, the judge has moved: the text report
  withholds every verdict, lists the rows as UNVERIFIED and the run exits 7, while --json and
  --out still carry them. A miss
  is a defect in the plugin's calibration to report; the document's author cannot fix it. Under
  --soft a miss reports each item not settled by code or a kept answer unverified instead.
  --no-cache re-asks the controls too.

Environment
  classifier          the config's field naming the classifier that answers: an adapter name
                      under adapters/: decider (the default), typesafe or none. When an item
                      is not settled by code, the config is the one resolve-config.sh finds
                      for the --root folder, or else for the nearest folder above it up to the
                      filesystem root. A value the config sets wins over PDEX_CLASSIFIER,
                      which is then not read; absent or null, the variable applies. Any other
                      value (exit 8), a config that is not one JSON object or a lookup that
                      fails (exit 3) stops the run before anything is sent, --soft or not.
                      none sends nothing and hands over, whether or not the key is set
  PDEX_CLASSIFIER  the classifier that answers when the config sets none: an adapter
                      name under adapters/ (default decider), or the path of a module that
                      exports \`adapter\`
  PERPLEXITY_API_KEY  the decider adapter's key
  TYPESAFE_API_KEY    the typesafe adapter's key. Without the classifier's key, or with a key
                      it rejects, the run hands over, as under Hand-over above
  TYPESAFE_BASE_URL   the address the typesafe adapter sends to, in place of
                      https://api.typesafe.ai
  XDG_CACHE_HOME      answers are kept under $XDG_CACHE_HOME/pdex/validate (~/.cache
                      without it), outside the project; --no-cache neither reads nor writes there

Exit codes
  0 clean   1 findings   2 nothing to check   3 input unreadable   6 bad pack or answer
  7 controls missed   8 the project config stops this check: fix the config's classifier
  9 questions handed over, also after a rejected key or an unreachable classifier
  10 answers file missing, incomplete or misshaped   64 usage`;

interface Args {
	validator: string;
	input?: string;
	root: string;
	diff?: string;
	range?: string;
	out?: string;
	answers?: string;
	cache: boolean;
	rendered?: string;
	soft: boolean;
	concurrency: number;
	json: boolean;
}

export function parseArgs(argv: string[]): Args {
	const a: Args = { validator: "", root: process.cwd(), concurrency: 8, json: false, soft: false, cache: true };
	const rest: string[] = [];
	for (let i = 0; i < argv.length; i++) {
		const v = argv[i]!;
		if (v === "--root") a.root = resolve(argv[++i] ?? "");
		else if (v === "--diff") a.diff = argv[++i];
		else if (v === "--range") a.range = argv[++i];
		else if (v === "--out") a.out = argv[++i];
		else if (v === "--rendered") a.rendered = argv[++i];
		else if (v === "--answers") a.answers = argv[++i] ?? "";
		else if (v === "--soft") a.soft = true;
		else if (v === "--no-cache") a.cache = false;
		else if (v === "--concurrency") a.concurrency = Number(argv[++i]);
		else if (v === "--json") a.json = true;
		else if (v.startsWith("--")) throw new ExitError(EXIT.usage, `unknown option ${v}`);
		else rest.push(v);
	}
	a.validator = rest[0] ?? "";
	a.input = rest[1];
	if (!a.validator) throw new ExitError(EXIT.usage, "name a validator");
	if (!packNames().includes(a.validator))
		throw new ExitError(EXIT.usage, `unknown validator "${a.validator}" — have: ${packNames().join(", ")}`);
	if (!Number.isFinite(a.concurrency) || a.concurrency < 1)
		throw new ExitError(EXIT.usage, "--concurrency needs a positive number");
	if (a.range !== undefined && !/^[^\s.-][^\s]*\.\.[^\s]*[^\s.]$/.test(a.range))
		throw new ExitError(EXIT.usage, "--range needs <base>..<head>");
	if (a.range && a.validator !== "comments" && a.validator !== "findings")
		throw new ExitError(EXIT.usage, "--range applies to comments and findings only");
	if (a.range && a.diff) throw new ExitError(EXIT.usage, "pass --range or --diff, not both");
	if (a.out !== undefined && !a.out) throw new ExitError(EXIT.usage, "--out needs a file path");
	if (a.answers !== undefined && !a.answers) throw new ExitError(EXIT.usage, "--answers needs a file path");
	if (a.validator === "restatement" && !a.rendered)
		throw new ExitError(EXIT.usage, "restatement needs --rendered <freshly rendered template>");
	return a;
}

/** Above this many decisions the pairwise run warns before it starts. */
const SLOW_FROM_DECISIONS = 40;

interface Collected {
	items: Item[];
	/** Printed above the report — where a validator's cost is not obvious from its item count. */
	header?: string;
	/** Printed under "nothing to check" — where an empty result can mean the input has the wrong shape. */
	whyNothing?: () => string;
}

export function collect(a: Args): Collected {
	const needsInput = (): string => {
		if (!a.input) throw new ExitError(EXIT.usage, `${a.validator} needs an input path`);
		return a.input;
	};
	switch (a.validator) {
		case "citations":
			return { items: extractCitations(needsInput(), a.root) };
		case "specs":
			return { items: extractSpecs(needsInput()), whyNothing: () => whyNoSpecs(needsInput()) };
		case "findings": {
			const diff = readDiff(a.root, a.diff, a.range);
			return { items: extractFindings(needsInput(), a.root, addedLines(diff, a.diff ? a.root : diffBase(a.root))) };
		}
		case "comments":
			return { items: extractComments(readDiff(a.root, a.diff, a.range)) };
		case "restatement":
			return { items: extractRestatement(needsInput(), a.rendered!) };
		case "provenance":
			return { items: extractProvenance(needsInput()) };
		case "conflicts": {
			const doc = needsInput();
			const n = parsePlan(doc).decisions.length;
			if (n > SLOW_FROM_DECISIONS)
				process.stderr.write(`validate: ${n} decisions make ${pairCount(n)} pairs — this run will be slow.\n`);
			return { items: extractConflicts(doc), header: `${n} decisions, ${pairCount(n)} pairs` };
		}
		case "gaps":
			return { items: extractGaps(needsInput()) };
		case "ownership":
			return { items: extractChoices(needsInput()) };
		case "narration":
		case "history":
			return { items: extractSentences(needsInput()) };
		case "material":
			return { items: extractMaterial(needsInput()) };
		case "dispositions":
			return { items: extractDispositions(needsInput()) };
		default:
			throw new ExitError(EXIT.usage, `no extractor for "${a.validator}"`);
	}
}

export function render(pack: Pack, judged: Judged[]): string {
	const by = (o: string) => judged.filter((j) => j.outcome === o);
	const fail = by("fail");
	const review = by("review");
	const unverified = by("unverified");
	const out: string[] = [`${pack.title}`, `${judged.length} checked — ${fail.length} to fix, ${review.length} for you to decide, ${by("pass").length} clean`];
	const section = (title: string, rows: Judged[]) => {
		if (rows.length === 0) return;
		out.push("", title);
		for (const r of rows)
			out.push(`  ${r.where}  [${r.label}]${r.scope === "outside the diff" ? "  outside the diff" : ""}`, `    claim: ${r.claim}`, `    ${r.detail}`);
	};
	section("FIX", fail);
	section("DECIDE", review);
	section("UNVERIFIED — these were not checked, do not treat them as clean", unverified);
	// A confirmed defect on a line the change did not add is the row a reader has to see and would
	// otherwise not: a pass is not printed.
	section("OUTSIDE THE DIFF — confirmed, on lines the change did not add: read each Why", by("pass").filter((j) => j.scope === "outside the diff"));
	return out.join("\n");
}

export interface ControlMiss {
	id: string;
	expect: Outcome;
	got: Outcome;
	label: string;
	confidence: number | null;
}

export interface Checked {
	judged: Judged[];
	controls: { checked: number; missed: ControlMiss[] };
	/** Per item of `judged`: settled by code or by a kept answer, without the classifier. */
	settled?: boolean[];
}

/**
 * Judges `items` and the pack's `controls` in one batch and grades each control against its
 * `expect`. `opts.stats`, when given, counts `items` only.
 */
export async function judgeWithControls(pack: Pack, items: Item[], controls: Control[], opts: RunOptions = {}): Promise<Checked> {
	const asItems: Item[] = controls.map((c) => ({ id: `control:${c.id}`, where: `control ${c.id}`, claim: c.id, state: c.state }));
	const stats: RunStats = { reused: 0, asked: 0 };
	const all = await runPack(pack, [...items, ...asItems], { ...opts, stats });
	const kept = new Set(stats.kept);
	const settled = items.map((i) => !!i.decided || kept.has(i.id));
	const keptControls = asItems.filter((i) => kept.has(i.id)).length;
	if (opts.stats)
		Object.assign(opts.stats, {
			...stats,
			reused: stats.reused - keptControls,
			asked: stats.asked - (asItems.length - keptControls),
			kept: items.filter((i) => kept.has(i.id)).map((i) => i.id),
		});
	const judged = all.slice(0, items.length);
	// Unverified means unanswered (no classifier, or a --soft run that could not reach it): unchecked, not missed.
	const answered = controls.map((c, n) => ({ c, j: all[items.length + n]! })).filter(({ j }) => j.outcome !== "unverified");
	const missed = answered
		.filter(({ c, j }) => j.outcome !== c.expect)
		.map(({ c, j }) => ({ id: c.id, expect: c.expect, got: j.outcome, label: j.label, confidence: j.confidence ?? null }));
	const check = { checked: answered.length, missed };
	// A run no classifier answered carries the --soft verdicts, so its JSON is the --soft document.
	if (missed.length === 0 || (!opts.soft && stats.missing === undefined)) return { judged, controls: check, settled };
	const why = `not checked (control ${missed.map((m) => m.id).join(", ")} missed: the judge has moved from the pack's calibration) — handle this one yourself`;
	return {
		judged: judged.map((j, n) =>
			settled[n]
				? j
				: { id: j.id, where: j.where, claim: j.claim, ...(j.scope ? { scope: j.scope } : {}), outcome: "unverified" as const, label: "unverified", detail: why },
		),
		controls: check,
		settled,
	};
}

function renderWithheld(pack: Pack, run: Checked): string {
	return [
		pack.title,
		"CONTROLS MISSED — the judge no longer answers the way this pack was calibrated; these verdicts are withheld",
		...run.controls.missed.map(
			(m) => `  ${m.id}  expected ${m.expect}, got ${m.got} (${m.label} ${m.confidence === null ? "n/a" : m.confidence.toFixed(2)})`,
		),
		`${run.judged.length} of this run's items withheld — a defect in the plugin's calibration to report, not one the document can fix`,
		"",
		"UNVERIFIED — these were not checked, do not treat them as clean",
		...run.judged.map((j) => `  ${j.where}`),
	].join("\n");
}

/** The text and JSON reports and the exit code for a finished run. A missed control withholds the text verdicts unless `soft`. */
export function report(pack: Pack, run: Checked, o: { soft: boolean; reused: number; header?: string }): { text: string; json: string; code: number } {
	const json = `${JSON.stringify({ pack: pack.id, ...(o.header ? { header: o.header } : {}), reused: o.reused, judged: run.judged, controls: run.controls }, null, 2)}\n`;
	if (run.controls.missed.length > 0 && !o.soft) return { text: renderWithheld(pack, run), json, code: EXIT.controlsMissed };
	const reused = o.reused ? `\n${o.reused} of these reused an earlier answer to the same text` : "";
	return {
		text: `${render(pack, run.judged)}${reused}`,
		json,
		code: run.judged.some((j) => j.outcome !== "pass") ? EXIT.findings : EXIT.clean,
	};
}

/** What picks a run's items, which names its hand-over file. */
function handOverInput(a: Args): (string | null)[] {
	const path = (p?: string) => (p === undefined ? null : resolve(p));
	return [path(a.input), a.root, path(a.diff), a.range ?? null, path(a.rendered)];
}

async function main(): Promise<number> {
	const argv = process.argv.slice(2);
	if (argv.length === 0 || argv.includes("--help") || argv.includes("-h")) {
		process.stdout.write(`${USAGE}\n`);
		return EXIT.clean;
	}
	const a = parseArgs(argv);
	const pack = loadPack(a.validator);
	const controls = loadControls(a.validator);
	const { items, header, whyNothing } = collect(a);
	if (items.length === 0) {
		if (header && !a.json) process.stdout.write(`${header}\n`);
		process.stdout.write(`${pack.title}\nnothing to check.\n${whyNothing ? `${whyNothing()}\n` : ""}`);
		return EXIT.nothingToCheck;
	}
	// A hand-over prints its line alone and a bad answers file prints nothing; every other run prints
	// the header once: before the selected adapter is asked, or else when the run stops.
	let headed = !header || a.json;
	const printHeader = () => {
		if (!headed) process.stdout.write(`${header}\n`);
		headed = true;
	};
	const stats: RunStats = { reused: 0, asked: 0 };
	let run: Checked;
	try {
		run = await judgeWithControls(pack, items, controls, {
			concurrency: a.concurrency,
			soft: a.soft,
			root: a.root,
			stats,
			...(a.cache ? { cacheDir: defaultCacheDir() } : {}),
			...(a.answers ? { answers: () => answersClassifier(a.answers!), keep: false } : {}),
			fallback: handOverClassifier(handOverPaths(a.validator, handOverInput(a))),
			beforeAsk: printHeader,
		});
	} catch (err) {
		const e = toExitError(err);
		if (e.code !== EXIT.handedOver) {
			if (e.code !== EXIT.badAnswers) printHeader();
			throw e;
		}
		(a.json ? process.stderr : process.stdout).write(`${e.message}\n`);
		return e.code;
	}
	printHeader();
	const r = report(pack, run, { soft: a.soft, reused: stats.reused, ...(header ? { header } : {}) });
	if (a.out) writeFileSync(a.out, r.json);
	process.stdout.write(a.json ? r.json : `${r.text}\n`);
	return r.code;
}

/** argv[1] as typed, made real: import.meta.url is already a real path, so a symlink on the way must not hide a direct run. */
function invokedPath(): string | undefined {
	const typed = process.argv[1];
	if (!typed) return undefined;
	try {
		return realpathSync(typed);
	} catch {
		return resolve(typed);
	}
}

// Only when run directly, so the tests can import the pieces above.
if (fileURLToPath(import.meta.url) === invokedPath()) {
	try {
		process.exitCode = await main();
	} catch (err) {
		const e = toExitError(err);
		process.stderr.write(`validate: ${e.message}\n`);
		process.exitCode = e.code;
	}
}
