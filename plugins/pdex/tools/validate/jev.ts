/** Run a pack: reuse kept answers, ask the classifier for the rest, judge every item. */
import { EXIT, ExitError, type Item, type Judged, type Pack } from "./types.ts";
import { judge } from "./gate.ts";
import { cacheKey, readCached, writeCached } from "./cache.ts";
import { configuredClassifier, selectAdapter, type Adapter, type Classifier, type Transport } from "./classifier.ts";

/** The line above a hand-over names the failure: a rejected key, no answer after the retries, or any other error. */
export const FAILURE_LABELS = { keyRejected: "KEY REJECTED", unreachable: "CLASSIFIER UNREACHABLE", error: "CLASSIFIER ERROR" } as const;

export interface RunStats {
	reused: number;
	asked: number;
	/** Set when items needed a classifier and none was configured: what was missing. */
	missing?: string;
	/** The ids of the items a kept answer settled, read before this run keeps any. */
	kept?: string[];
}

export interface RunOptions extends Transport {
	/** Asked instead of the adapter the config or `PDEX_CLASSIFIER` names; its answers are kept under the pack's model. */
	classifier?: Classifier;
	/**
	 * Builds the classifier asked in place of the selected adapter. When an item is not settled by code
	 * the config is read first, so a config the run cannot act on stops it before any answer is read.
	 */
	answers?: () => Classifier;
	/** Asked when the selected adapter has no classifier (`none`, or its key unset), or its classifier rejects the key or cannot be reached. */
	fallback?: Classifier;
	/** Called just before the selected adapter's classifier is asked; never before `answers` or `fallback`. */
	beforeAsk?: () => void;
	/** False: reuse kept answers but keep none of this run's; the cache key names the selected adapter's model, which did not give them. */
	keep?: boolean;
	/** Where the config lookup starts; the working directory when unset. */
	root?: string;
	concurrency?: number;
	/**
	 * Without a `fallback`, report every item `unverified` instead of failing when the classifier
	 * is unreachable or rejects its key. Only for a check whose caller has a correct answer
	 * without it — `update` puts an unjudged hunk to the user. A check whose whole purpose is
	 * verification must never run soft.
	 */
	soft?: boolean;
	/** Where answers are reused from and kept. The CLI passes one; unset, every item is asked. */
	cacheDir?: string;
	/** Filled in by the run: how many answers came from the cache and how many were asked. */
	stats?: RunStats;
}

export async function runPack(pack: Pack, items: Item[], opts: RunOptions = {}): Promise<Judged[]> {
	const cached = new Map<string, Record<string, unknown>>();
	const keys = new Map<string, string>();
	const root = opts.root ?? process.cwd();
	const undecided = items.filter((i) => !i.decided);
	// Selected before the cache is read: the key names the model the adapter asks.
	const selected = opts.cacheDir && !opts.classifier && undecided.length > 0 ? await selectAdapter(root) : undefined;
	if (opts.cacheDir) {
		const model = selected?.model ?? pack.model;
		for (const i of undecided) {
			const key = cacheKey(pack, i.state, model);
			keys.set(i.id, key);
			const hit = readCached(opts.cacheDir, pack, key);
			if (hit) cached.set(i.id, hit);
		}
	}
	const pending = undecided.filter((i) => !cached.has(i.id));
	if (opts.stats) Object.assign(opts.stats, { reused: cached.size, asked: pending.length, kept: [...cached.keys()] });
	if (!opts.classifier && opts.answers && pending.length > 0 && !selected) configuredClassifier(root);
	// Built when nothing is pending too, so an answers file the run names is always checked.
	let classifier = opts.classifier ?? opts.answers?.();
	if (pending.length === 0) return items.map((i) => judge(pack, i, cached.get(i.id) ?? null));

	let adapter: Adapter | undefined;
	if (!classifier) adapter = selected ?? (await selectAdapter(root));

	let answers: Record<string, unknown>[];
	const received = new Map<number, Record<string, unknown>>();
	let receiving = true;
	const onAnswer = (n: number, answer: Record<string, unknown>) => {
		if (receiving) received.set(n, answer);
	};
	try {
		// Building the client is part of the request: a constructor that throws is softened like a failed call.
		if (adapter) {
			const { fetch, apiKey, retry } = opts;
			classifier = adapter.create({ fetch, apiKey, retry, model: pack.model, concurrency: opts.concurrency ?? 8 }) ?? opts.fallback;
		}
		if (!classifier) {
			if (opts.stats) opts.stats.missing = adapter!.missing;
			return unasked(pack, items, cached, `not checked (no classifier configured: ${adapter!.missing}) — handle this one yourself`);
		}
		if (adapter && classifier !== opts.fallback) opts.beforeAsk?.();
		answers = await classifier.ask(pending.map((i) => i.state), pack.questions, onAnswer);
	} catch (err) {
		receiving = false;
		const kept = keepReceived(pack, pending, received, keys, opts);
		const e = toExitError(err);
		if (!adapter || !opts.fallback || classifier === opts.fallback || !isTransport(e)) return softenOrThrow(e, pack, items, opts, cached);
		// A kept answer is reused by the --answers run, so its item is not handed over.
		const rest = pending.filter((_, n) => !kept.has(n));
		const late = await askAfterFailure(opts.fallback, failureLine(err, e), rest.map((i) => i.state), pack.questions);
		let next = 0;
		answers = Array.isArray(late) && late.length === rest.length ? pending.map((_, n) => kept.get(n) ?? late[next++]!) : late;
	}
	if (!Array.isArray(answers) || answers.length !== pending.length)
		throw new ExitError(EXIT.badPack, `the classifier returned ${Array.isArray(answers) ? answers.length : "no"} answers for ${pending.length} items`);
	let judged: Judged[];
	try {
		// Checked before judging, so a malformed answer never reaches the gate or the cache.
		answers.forEach((a, n) => {
			if (typeof a !== "object" || a === null || Array.isArray(a))
				throw new ExitError(EXIT.badPack, `the classifier's answer ${n + 1} of ${pending.length} (item ${pending[n]!.id}) is not an object`);
		});
		const byId = new Map([...cached, ...pending.map((i, n) => [i.id, answers[n]!] as const)]);
		judged = items.map((i) => judge(pack, i, byId.get(i.id) ?? null));
	} catch (err) {
		// The answers the gate accepts are kept, so the next run asks only the malformed ones.
		keepReceived(pack, pending, new Map(answers.map((a, n) => [n, a])), keys, opts);
		throw err;
	}
	// Only after the gate accepted them: a malformed answer kept would fail every later run too.
	if (opts.cacheDir && opts.keep !== false) pending.forEach((i, n) => writeCached(opts.cacheDir!, pack, keys.get(i.id)!, answers[n]!));
	return judged;
}

/** Every item code or a kept answer settles is judged; every other one is `unverified` with `why`. */
function unasked(pack: Pack, items: Item[], cached: Map<string, Record<string, unknown>>, why: string): Judged[] {
	return items.map((i) =>
		i.decided || cached.has(i.id)
			? judge(pack, i, cached.get(i.id) ?? null)
			: { id: i.id, where: i.where, claim: i.claim, ...(i.scope ? { scope: i.scope } : {}), outcome: "unverified" as const, label: "unverified", detail: why },
	);
}

/**
 * A transport failure under --soft becomes an unverified verdict per item. A bad pack or a
 * malformed answer is a defect in this tool and still throws: softening it would hide a bug
 * behind a word that reads like a network hiccup.
 */
function softenOrThrow(
	err: unknown,
	pack: Pack,
	items: Item[],
	opts: RunOptions,
	cached: Map<string, Record<string, unknown>>,
): Judged[] {
	const e = toExitError(err);
	if (!opts.soft || !isTransport(e)) throw e;
	return unasked(pack, items, cached, `not checked (${e.message}) — handle this one yourself`);
}

function isTransport(e: ExitError): boolean {
	return e.code === EXIT.noApiKey || e.code === EXIT.apiFailed;
}

/**
 * Keeps each answer received before the classifier failed that the gate accepts, as a finished run
 * keeps its answers. Returns the ones written, by position in `pending`.
 */
function keepReceived(
	pack: Pack,
	pending: Item[],
	received: Map<number, Record<string, unknown>>,
	keys: Map<string, string>,
	opts: RunOptions,
): Map<number, Record<string, unknown>> {
	const kept = new Map<number, Record<string, unknown>>();
	if (!opts.cacheDir || opts.keep === false) return kept;
	for (const [n, answer] of received) {
		if (typeof answer !== "object" || answer === null || Array.isArray(answer)) continue;
		try {
			judge(pack, pending[n]!, answer);
		} catch {
			continue;
		}
		if (writeCached(opts.cacheDir, pack, keys.get(pending[n]!.id)!, answer)) kept.set(n, answer);
	}
	return kept;
}

/** Names a failure: a reply the service gave that cannot be used, or a thrown value that is no ExitError, is a classifier error. */
function failureLine(err: unknown, e: ExitError): string {
	if (!(err instanceof ExitError) || err.answered) return `${FAILURE_LABELS.error}: ${err instanceof Error ? err.message : String(err)}`;
	return `${e.code === EXIT.noApiKey ? FAILURE_LABELS.keyRejected : FAILURE_LABELS.unreachable}: ${e.message}`;
}

/** Asks `fallback` after the adapter's classifier failed; a hand-over prints `failure` on the line above its own. */
async function askAfterFailure(fallback: Classifier, failure: string, states: unknown[], questions: Pack["questions"]): Promise<Record<string, unknown>[]> {
	try {
		return await fallback.ask(states, questions);
	} catch (err) {
		const e = toExitError(err);
		if (e.code !== EXIT.handedOver) throw e;
		throw new ExitError(EXIT.handedOver, `${failure}\n${e.message}`);
	}
}

/** Any throwable becomes a named exit; an adapter maps its own errors before they reach here. */
export function toExitError(err: unknown): ExitError {
	if (err instanceof ExitError) return err;
	return new ExitError(EXIT.apiFailed, `classifier request failed: ${err instanceof Error ? err.message : String(err)}`);
}
