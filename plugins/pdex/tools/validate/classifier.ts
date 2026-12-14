/** The classifier port: what the validators ask, and how the adapter that answers is chosen. */
import { spawnSync } from "node:child_process";
import { readFileSync, readdirSync, realpathSync } from "node:fs";
import { dirname, resolve } from "node:path";
import { fileURLToPath, pathToFileURL } from "node:url";
import { EXIT, ExitError, type Pack } from "./types.ts";

export type Questions = Pack["questions"];

export interface Classifier {
	/**
	 * One answer object per state, keyed by question id, in input order. `onAnswer`, when given, is
	 * called with each answer and its state's position as it arrives, so a later failure loses none.
	 */
	ask(states: readonly unknown[], questions: Questions, onAnswer?: (index: number, answer: Record<string, unknown>) => void): Promise<Record<string, unknown>[]>;
}

/** Transport settings an adapter may honour; the tests inject `fetch` and a short `retry`. */
export interface Transport {
	fetch?: (input: string, init?: RequestInit) => Promise<Response>;
	apiKey?: string;
	retry?: Readonly<Record<string, unknown>>;
}

export interface AdapterOptions extends Transport {
	model: string;
	concurrency: number;
}

export interface Adapter {
	/** `null` when the adapter lacks its key: the run then asks the fallback, or reports each unasked item unverified. */
	create(opts: AdapterOptions): Classifier | null;
	/** What is missing when `create` returns `null`, as a run without a fallback names it in each unasked item. */
	missing: string;
	/** The model this adapter asks when that is not the pack's model; it names the answers in the cache. */
	model?: string;
}

export const DEFAULT_ADAPTER = "decider";

const ADAPTER_NAME = /^[a-z][a-z0-9-]*$/;
const ADAPTERS = new URL("./adapters/", import.meta.url);
const LOOKUP = fileURLToPath(new URL("../../skills/init/scripts/resolve-config.sh", import.meta.url));

/**
 * The adapter a run started at `root` asks: the one the nearest config's `classifier` names, or,
 * when no config is found or it sets no value, the one PDEX_CLASSIFIER names, decider
 * when that is unset or empty. A config value wins without the variable being read.
 */
export async function selectAdapter(root: string): Promise<Adapter> {
	return loadAdapter(configuredClassifier(root) ?? (process.env.PDEX_CLASSIFIER || DEFAULT_ADAPTER));
}

/**
 * The adapter name the nearest config's `classifier` sets for a run started at `root`, or null
 * when no config is found or it sets none. A value the run cannot act on, a config that is not one
 * JSON object or a failed lookup throws.
 */
export function configuredClassifier(root: string): string | null {
	const config = findConfig(root);
	return config === null ? null : readClassifier(config);
}

/**
 * The config the lookup finds for `root` or the nearest folder above it; null when no folder up to
 * the filesystem root has one. The walk climbs the physical parents, every symbolic link resolved;
 * a root that cannot be resolved is passed as given, and the lookup then refuses it.
 */
function findConfig(root: string): string | null {
	let start = resolve(root);
	try {
		start = realpathSync(start);
	} catch {
		// Kept as given: the lookup's refusal names the folder.
	}
	for (let dir = start; ; dir = dirname(dir)) {
		const r = spawnSync("sh", [LOOKUP, "--project-root", dir, "--config-only"], { encoding: "utf8" });
		if (r.error || r.status !== 0) {
			const said = r.error ? r.error.message : (r.stderr ?? "").trim().split("\n")[0] || `exit ${r.status ?? r.signal}`;
			throw new ExitError(EXIT.inputUnreadable, `the config lookup failed for ${JSON.stringify(dir)}: "${said}"`);
		}
		const line = r.stdout.split("\n").find((l) => l.startsWith("config: "));
		if (line) return line.slice("config: ".length);
		if (dirname(dir) === dir) return null;
	}
}

/** The adapter name the config's `classifier` sets, or null when it sets none. */
function readClassifier(config: string): string | null {
	let data: unknown;
	try {
		data = JSON.parse(readFileSync(config, "utf8"));
	} catch (e) {
		throw new ExitError(EXIT.inputUnreadable, `cannot read the config ${config}: ${(e as Error).message.split("\n")[0]}`);
	}
	if (typeof data !== "object" || data === null || Array.isArray(data))
		throw new ExitError(EXIT.inputUnreadable, `the config ${config} is not one JSON object`);
	const value = (data as Record<string, unknown>).classifier;
	if (value === undefined || value === null) return null;
	const names = readdirSync(ADAPTERS)
		.filter((f) => f.endsWith(".ts"))
		.map((f) => f.slice(0, -".ts".length))
		.filter((n) => ADAPTER_NAME.test(n))
		.sort();
	if (typeof value === "string" && names.includes(value)) return value;
	throw new ExitError(EXIT.configStops, `the config ${config} sets classifier to ${JSON.stringify(value)}; it can hold ${names.join(", ")} or null`);
}

/**
 * The adapter `name` selects: a bare name is `adapters/<name>.ts`, a value holding a slash is a
 * module path. The module exports `adapter`.
 */
export async function loadAdapter(name: string): Promise<Adapter> {
	let url: URL;
	if (name.includes("/")) url = pathToFileURL(resolve(name));
	else if (ADAPTER_NAME.test(name)) url = new URL(`./adapters/${name}.ts`, import.meta.url);
	else throw new ExitError(EXIT.usage, `PDEX_CLASSIFIER "${name}" is neither an adapter name nor a module path`);
	let mod: { adapter?: Partial<Adapter> };
	try {
		mod = (await import(url.href)) as typeof mod;
	} catch (e) {
		throw new ExitError(EXIT.usage, `cannot load the classifier adapter "${name}": ${(e as Error).message}`);
	}
	const a = mod.adapter;
	if (!a || typeof a.create !== "function" || typeof a.missing !== "string")
		throw new ExitError(EXIT.usage, `the classifier adapter "${name}" exports no adapter with create() and missing`);
	return a as Adapter;
}

/** Run `fn` over `items` with at most `limit` in flight, preserving input order. */
export async function mapLimit<T, R>(items: readonly T[], limit: number, fn: (item: T, index: number) => Promise<R>): Promise<R[]> {
	const out = new Array<R>(items.length);
	let next = 0;
	const workers = Array.from({ length: Math.min(limit, items.length) }, async () => {
		for (;;) {
			const i = next++;
			if (i >= items.length) return;
			out[i] = await fn(items[i]!, i);
		}
	});
	await Promise.all(workers);
	return out;
}
