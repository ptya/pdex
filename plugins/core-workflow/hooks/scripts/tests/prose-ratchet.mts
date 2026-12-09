/**
 * The runtime prose standard's checkable rules, as per-file counts (RUNTIME-PROSE.md at the repo root).
 *
 *   node prose-ratchet.mts            print every nonzero count as "metric<TAB>file<TAB>count"
 *   node prose-ratchet.mts --check    compare with prose-ratchet.baseline; exit 1 on any difference
 *   node prose-ratchet.mts --lower    rewrite the baseline where a count fell; never raises one
 *   node prose-ratchet.mts --canary <file>...   print the counts for those files alone
 *
 * A count may fall, never rise, and a fall must be recorded: --check fails on both, so the
 * baseline always states the tree and the gain cannot be spent again later.
 */
import { readFileSync, writeFileSync, readdirSync, existsSync } from "node:fs";
import { join, relative } from "node:path";
import { execFileSync } from "node:child_process";
import { extractSentences } from "../../../tools/validate/extract/sentences.ts";

const TESTS = import.meta.dirname;
const PLUGIN = join(TESTS, "..", "..", "..");
const ROOT = join(PLUGIN, "..", "..");
const SKILLS = join(PLUGIN, "skills");
const BASELINE = join(TESTS, "prose-ratchet.baseline");
const STANDARD = join(ROOT, "RUNTIME-PROSE.md");

const LONG_SENTENCE = 30;
const SHINGLE = 12;

const md = (dir: string) => (existsSync(dir) ? readdirSync(dir).filter((f) => f.endsWith(".md")).map((f) => join(dir, f)) : []);
const skillDirs = readdirSync(SKILLS).map((d) => join(SKILLS, d)).filter((d) => existsSync(join(d, "SKILL.md")));
const files = [
	...skillDirs.map((d) => join(d, "SKILL.md")),
	...skillDirs.flatMap((d) => md(join(d, "references"))),
	...md(join(SKILLS, "init", "references", "slots")),
	...md(join(SKILLS, "init", "stacks")),
	...md(join(PLUGIN, "agents")),
].sort();

/** The standard's lists, read from the document rather than copied here. */
function standard() {
	const text = readFileSync(STANDARD, "utf8");
	const section = (name: string) => {
		const m = text.match(new RegExp(`^## ${name}\\n([\\s\\S]*?)(?=^## |$(?![\\s\\S]))`, "m"));
		if (!m) throw new Error(`${STANDARD}: no "## ${name}" section`);
		return m[1]!;
	};
	const list = (name: string) => section(name).trim().split(/\s*,\s*/).filter(Boolean);
	const glossary = section("Glossary")
		.split("\n")
		.filter((l) => /^\|/.test(l) && !/^\|\s*-/.test(l) && !/^\|\s*Term\s*\|/.test(l))
		.flatMap((l) => l.split("|")[2]!.split(",").map((p) => p.trim()).filter(Boolean));
	const out = { words: list("Banned words"), phrases: list("Banned phrases"), glossary };
	if (!out.words.length || !out.phrases.length || !out.glossary.length) throw new Error(`${STANDARD}: an empty list`);
	return out;
}

/** The file's lines outside code fences, frontmatter blanked. */
function proseLines(text: string): string[] {
	let fenced = false;
	let lines = text.split(/\r?\n/);
	if (lines[0]?.trim() === "---") {
		const end = lines.findIndex((l, i) => i > 0 && l.trim() === "---");
		if (end > 0) lines = lines.map((l, i) => (i <= end ? "" : l));
	}
	return lines.map((l) => {
		if (/^\s*(```|~~~)/.test(l)) {
			fenced = !fenced;
			return "";
		}
		return fenced ? "" : l;
	});
}

const escape = (s: string) => s.replace(/[.*+?^${}()|[\]\\]/g, "\\$&");
const countOf = (text: string, phrase: string) =>
	(text.match(new RegExp(`(?<![\\w-])${escape(phrase).replace(/ /g, "\\s+")}(?![\\w-])`, "gi")) ?? []).length;

function shingles(lines: string[]): Set<string> {
	const words = lines.join(" ").toLowerCase().replace(/[`*_|#>]/g, " ").split(/\s+/).filter(Boolean);
	const out = new Set<string>();
	for (let i = 0; i + SHINGLE <= words.length; i++) out.add(words.slice(i, i + SHINGLE).join(" "));
	return out;
}

/** Every `--help` a bundled script prints: the report keys a skill may name. */
function helpText(): string {
	let all = "";
	for (const d of skillDirs) {
		const dir = join(d, "scripts");
		if (!existsSync(dir)) continue;
		for (const f of readdirSync(dir).filter((x) => x.endsWith(".sh"))) {
			try {
				all += execFileSync("sh", [join(dir, f), "--help"], { encoding: "utf8", stdio: ["ignore", "pipe", "pipe"] });
			} catch (e) {
				all += (e as { stdout?: string }).stdout ?? "";
			}
		}
	}
	return all;
}

export function measure(files: string[]): Map<string, number> {
	const std = standard();
	const help = helpText();
	const counts = new Map<string, number>();
	const put = (metric: string, file: string, n: number) => {
		if (n > 0) counts.set(`${metric}\t${relative(PLUGIN, file)}`, n);
	};
	const prose = new Map(files.map((f) => [f, proseLines(readFileSync(f, "utf8"))]));
	const shingleSets = new Map([...prose].map(([f, l]) => [f, shingles(l)]));
	for (const f of files) {
		const lines = prose.get(f)!;
		const nonTable = lines.filter((l) => !/^\s*\|/.test(l)).join("\n");
		const all = lines.join("\n");
		// Rule 1: one instruction per sentence.
		put("long", f, extractSentences(f).filter((i) => (i.claim as string).split(/\s+/).length > LONG_SENTENCE).length);
		// Rule 3: exit codes live in a table.
		put("exit", f, (nonTable.match(/(?<![\w-])exit \d+\b/gi) ?? []).length);
		// Rules 4 and 6: banned phrases and words.
		put("phrase", f, std.phrases.reduce((n, p) => n + countOf(all, p), 0));
		put("word", f, std.words.reduce((n, w) => n + countOf(all, w), 0));
		// Rule 5: a glossary synonym.
		put("synonym", f, std.glossary.reduce((n, p) => n + countOf(all, p), 0));
		// Rule 7: each rule once.
		const mine = shingleSets.get(f)!;
		let shared = 0;
		for (const s of mine) for (const [g, other] of shingleSets) if (g !== f && other.has(s)) { shared++; break; }
		put("shared", f, shared);
		// Rule 9: a file-wide convention once.
		put("convention", f, Math.max(0, countOf(all, "relative to this skill file") - 1));
		// Rule 8: a report key a skill names is one a bundled script's --help documents.
		if (!f.endsWith("SKILL.md") && !f.includes("/references/")) continue;
		const keys = new Set((all.match(/`([a-z][a-z_]*:)`/g) ?? []).map((k) => k.slice(1, -1)));
		put("key", f, [...keys].filter((k) => !help.includes(k)).length);
	}
	return counts;
}

function readBaseline(): Map<string, number> {
	const out = new Map<string, number>();
	if (!existsSync(BASELINE)) return out;
	for (const line of readFileSync(BASELINE, "utf8").split("\n")) {
		if (!line.trim() || line.startsWith("#")) continue;
		const [metric, file, n] = line.split("\t");
		out.set(`${metric}\t${file}`, Number(n));
	}
	return out;
}

function writeBaseline(m: Map<string, number>) {
	const head = "# prose-ratchet.mts --lower rewrites this file; a count here may fall, never rise.\n";
	writeFileSync(BASELINE, head + [...m].sort(([a], [b]) => a.localeCompare(b)).map(([k, n]) => `${k}\t${n}`).join("\n") + "\n");
}

const mode = process.argv[2] ?? "";
const now = measure(mode === "--canary" ? process.argv.slice(3).sort() : files);
if (mode === "" || mode === "--canary") {
	for (const [k, n] of [...now].sort(([a], [b]) => a.localeCompare(b))) console.log(`${k}\t${n}`);
} else if (mode === "--check" || mode === "--lower") {
	const base = readBaseline();
	const rose: string[] = [];
	const fell: string[] = [];
	for (const k of new Set([...base.keys(), ...now.keys()])) {
		const b = base.get(k) ?? 0;
		const n = now.get(k) ?? 0;
		if (n > b) rose.push(`${k}\t${b} -> ${n}`);
		else if (n < b) fell.push(`${k}\t${b} -> ${n}`);
	}
	if (mode === "--lower") {
		if (rose.length) {
			console.error(`refusing: counts rose, and --lower never raises one:\n${rose.join("\n")}`);
			process.exit(1);
		}
		const next = new Map([...base].map(([k, b]) => [k, Math.min(b, now.get(k) ?? 0)] as [string, number]).filter(([, n]) => n > 0));
		writeBaseline(next);
		console.log(`lowered ${fell.length} count(s)`);
	} else {
		if (rose.length) console.log(`ROSE (rewrite the new prose to the standard, RUNTIME-PROSE.md):\n${rose.join("\n")}`);
		if (fell.length) console.log(`FELL (record the gain: node prose-ratchet.mts --lower):\n${fell.join("\n")}`);
		process.exit(rose.length || fell.length ? 1 : 0);
	}
} else {
	console.error("usage: node prose-ratchet.mts [--check | --lower | --canary <file>...]");
	process.exit(64);
}
