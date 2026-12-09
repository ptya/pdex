/** Runs cli.ts as a child process with the fetch stub loaded, and returns everything the run leaves behind. */
import { spawnSync } from "node:child_process";
import { copyFileSync, existsSync, mkdirSync, mkdtempSync, readFileSync, readdirSync, realpathSync, rmSync, statSync, writeFileSync } from "node:fs";
import { dirname, join } from "node:path";
import { tmpdir } from "node:os";
import { pathToFileURL } from "node:url";

const FIXTURES = import.meta.dirname;
export const CLI = join(FIXTURES, "..", "..", "cli.ts");
export const FAKE = join(FIXTURES, "fake-classifier.ts");
const STUB = pathToFileURL(join(FIXTURES, "fetch-stub.ts")).href;
const LOOKUP = join(FIXTURES, "..", "..", "..", "..", "skills", "init", "scripts", "resolve-config.sh");

export interface Ran {
	code: number | null;
	out: string;
	err: string;
	/** One line per request the stub answered, sorted. */
	requests: string[];
	/** Every file under the run's cache folder, by relative path, with its text. */
	cache: Record<string, string>;
}

export interface RunOpts {
	cwd: string;
	/** Set, or unset where the value is undefined, over a copy of this process's environment. */
	env?: Record<string, string | undefined>;
	/** XDG_CACHE_HOME; a fresh folder when unset. */
	cache?: string;
	cli?: string;
}

/**
 * The run starts from an environment without the keys, the variable and the fake's settings, so
 * the shell's values never reach it. TYPESAFE_BASE_URL points at a closed loopback port, so a run
 * whose stub failed to load still sends nothing off the machine; the stub's log file then does
 * not exist, and this throws.
 */
export function runCli(args: string[], o: RunOpts): Ran {
	const work = mkdtempSync(join(tmpdir(), "validate-run-"));
	const log = join(work, "requests.log");
	const cache = o.cache ?? join(work, "cache");
	const env: NodeJS.ProcessEnv = { ...process.env, XDG_CACHE_HOME: cache, FETCH_STUB_LOG: log, TYPESAFE_BASE_URL: "http://127.0.0.1:9" };
	for (const k of ["TYPESAFE_API_KEY", "PERPLEXITY_API_KEY", "CORE_WORKFLOW_CLASSIFIER", "FAKE_CLASSIFIER_CHOICE", "FAKE_CLASSIFIER_NOUL"]) delete env[k];
	for (const [k, v] of Object.entries(o.env ?? {})) {
		if (v === undefined) delete env[k];
		else env[k] = v;
	}
	const r = spawnSync(process.execPath, ["--import", STUB, o.cli ?? CLI, ...args], { cwd: o.cwd, env, encoding: "utf8" });
	if (!existsSync(log)) throw new Error(`the fetch stub did not load; stderr: ${r.stderr}`);
	const requests = readFileSync(log, "utf8").split("\n").filter(Boolean).sort();
	const ran = { code: r.status, out: r.stdout, err: r.stderr, requests, cache: files(cache) };
	rmSync(work, { recursive: true, force: true });
	return ran;
}

function files(dir: string): Record<string, string> {
	if (!existsSync(dir)) return {};
	const rel = (readdirSync(dir, { recursive: true }) as string[]).filter((f) => statSync(join(dir, f)).isFile()).sort();
	return Object.fromEntries(rel.map((f) => [f, readFileSync(join(dir, f), "utf8")]));
}

/** The config file of `scope` in `project`, as the lookup names it. */
export function configPath(project: string, scope: "project" | "personal" = "project"): string {
	const r = spawnSync("sh", [LOOKUP, "--project-root", project, "--path", "config", "--scope", scope], { encoding: "utf8" });
	if (r.status !== 0) throw new Error(`resolve-config.sh --path config failed: ${r.stderr}`);
	return join(project, r.stdout.trim());
}

export function writeConfig(project: string, text: string, scope: "project" | "personal" = "project"): string {
	const p = configPath(project, scope);
	mkdirSync(dirname(p), { recursive: true });
	writeFileSync(p, text);
	return p;
}

/** A fresh project holding one input for each validator the unchanged-run cases cover. */
export function unchangedProject(): string {
	const p = realpathSync(mkdtempSync(join(tmpdir(), "validate-proj-")));
	mkdirSync(join(p, "src"));
	copyFileSync(join(FIXTURES, "proj", "src", "app.ts"), join(p, "src", "app.ts"));
	writeFileSync(join(p, "doc.md"), "Summed at `src/app.ts:2`.\nThe timeout is set at `src/app.ts:99`.\n");
	writeFileSync(
		join(p, "plan.md"),
		["## Tasks", "### C-1: One", "**Acceptance criteria:** the count is 1.", "### C-2: Two", "**Acceptance criteria:** `sh check.sh` exits 0.", ""].join("\n"),
	);
	writeFileSync(join(p, "choices.json"), `${JSON.stringify(["Named the helper formatAmount.", { choice: "Kept the existing error wording.", where: "src/app.ts" }])}\n`);
	return p;
}

export interface UnchangedCase {
	name: string;
	args: string[];
	env: Record<string, string>;
}

const INPUTS = [["citations", "doc.md"], ["specs", "plan.md"], ["ownership", "choices.json"]] as const;
const VARIANTS: { name: string; extra: string[]; env: Record<string, string> }[] = [
	{ name: "no key", extra: [], env: {} },
	{ name: "no key, soft", extra: ["--soft"], env: {} },
	{ name: "key", extra: [], env: { CORE_WORKFLOW_CLASSIFIER: "typesafe", TYPESAFE_API_KEY: "k" } },
	{ name: "key, json", extra: ["--json"], env: { CORE_WORKFLOW_CLASSIFIER: "typesafe", TYPESAFE_API_KEY: "k" } },
	{ name: "variable", extra: [], env: { CORE_WORKFLOW_CLASSIFIER: FAKE } },
	{ name: "variable and key", extra: [], env: { CORE_WORKFLOW_CLASSIFIER: FAKE, TYPESAFE_API_KEY: "k" } },
	{ name: "unusable variable", extra: [], env: { CORE_WORKFLOW_CLASSIFIER: "Not A Name" } },
];

/** Each validator under each variant, with relative inputs, so the outputs hold no folder of this machine. */
export const UNCHANGED_CASES: UnchangedCase[] = INPUTS.flatMap(([v, input]) =>
	VARIANTS.map((x) => ({ name: `${v}: ${x.name}`, args: [v, input, "--out", "out.json", ...x.extra], env: x.env })),
);

/** One case run in `project`, with the `--out` file it wrote, or null. */
export function runUnchanged(c: UnchangedCase, project: string, cli?: string): Ran & { outFile: string | null } {
	const outFile = join(project, "out.json");
	rmSync(outFile, { force: true });
	const ran = runCli(c.args, { cwd: project, env: c.env, ...(cli ? { cli } : {}) });
	return { ...ran, outFile: existsSync(outFile) ? readFileSync(outFile, "utf8") : null };
}
