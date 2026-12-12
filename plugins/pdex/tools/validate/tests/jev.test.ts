/** Transport: the classifier port, the missing key, the stubbed round trip, and how failures are named. */
import { test } from "node:test";
import assert from "node:assert/strict";
import { existsSync, mkdtempSync, readFileSync, realpathSync, writeFileSync } from "node:fs";
import { join } from "node:path";
import { tmpdir } from "node:os";
import { runPack, toExitError, type RunStats } from "../jev.ts";
import type { Classifier } from "../classifier.ts";
import { adapter as typesafe } from "../adapters/typesafe.ts";
import { cacheKey, readCached, writeCached } from "../cache.ts";
import { EXIT, ExitError, type Item, type Pack } from "../types.ts";
import { FAKE, runCli, unchangedProject } from "./fixtures/run-cli.ts";

// These cases are typesafe's; the ones about the default adapter set the variable themselves.
process.env.PDEX_CLASSIFIER = "typesafe";
// A config root outside any repository, so no project config overrides that variable.
const root = realpathSync(mkdtempSync(join(tmpdir(), "validate-root-")));

const pack: Pack = {
	id: "t", title: "t", model: "jev-1.13.0", minConfidence: 0.6,
	questions: { verdict: { type: "choice", instructions: "q", criteria: { good: "g", bad: "b" } } },
	verdict: { kind: "choice", question: "verdict", map: { good: "pass", bad: "fail" }, belowConfidence: "review" },
};
const items = (n: number): Item[] =>
	Array.from({ length: n }, (_, i) => ({ id: `i${i}`, where: `w${i}`, claim: `c${i}`, state: { i } }));

const ok = (choice: string, confidence = 0.95) =>
	new Response(JSON.stringify({ model: "jev-1.13.0", answers: { verdict: { type: "choice", choice, confidence, probabilities: { good: 1, bad: 0 } } }, usage: { input_tokens: 1, output_tokens: 1 } }), { status: 200, headers: { "content-type": "application/json" } });

/** Runs `fn` with these variables set, or unset where the value is undefined, and restores them. */
async function withEnv<T>(vars: Record<string, string | undefined>, fn: () => Promise<T>): Promise<T> {
	const saved = Object.fromEntries(Object.keys(vars).map((k) => [k, process.env[k]]));
	const put = (v: Record<string, string | undefined>) => {
		for (const [k, x] of Object.entries(v)) if (x === undefined) delete process.env[k]; else process.env[k] = x;
	};
	put(vars);
	try {
		return await fn();
	} finally {
		put(saved);
	}
}

test("no API key is an unverified outcome, never a quiet pass and never a thrown stop", async () => {
	await withEnv({ TYPESAFE_API_KEY: undefined, PERPLEXITY_API_KEY: undefined, PDEX_CLASSIFIER: "typesafe" }, async () => {
		const stats: RunStats = { reused: 0, asked: 0 };
		const judged = await runPack(pack, items(2), { root, stats });
		assert.ok(judged.every((j) => j.outcome === "unverified"), "an unchecked item is never pass");
		assert.equal(stats.asked, 2);
		assert.match(stats.missing ?? "", /TYPESAFE_API_KEY/);
	});
});

test("with a key, nothing is reported missing", async () => {
	const stats: RunStats = { reused: 0, asked: 0 };
	await runPack(pack, items(1), { root, apiKey: "k", stats, fetch: async () => ok("good") });
	assert.equal(stats.missing, undefined);
});

test("a decided item keeps its verdict when no classifier is configured", async () => {
	await withEnv({ TYPESAFE_API_KEY: undefined, PERPLEXITY_API_KEY: undefined, PDEX_CLASSIFIER: "typesafe" }, async () => {
		const decided: Item[] = [{ id: "d", where: "w", claim: "c", state: null, decided: { outcome: "fail", label: "no such file", detail: "gone" } }];
		const judged = await runPack(pack, [...decided, ...items(1)], { root });
		assert.equal(judged[0]!.outcome, "fail");
		assert.equal(judged[1]!.outcome, "unverified");
	});
});

test("an injected classifier is asked once, with every pending state in order, and its answers are judged", async () => {
	const seen: unknown[][] = [];
	const classifier: Classifier = {
		ask: async (states) => {
			seen.push([...states]);
			return states.map((_, n) => ({ verdict: { type: "choice", choice: n === 1 ? "bad" : "good", confidence: 0.9, probabilities: {} } }));
		},
	};
	const judged = await runPack(pack, items(3), { classifier });
	assert.deepEqual(seen, [[{ i: 0 }, { i: 1 }, { i: 2 }]]);
	assert.deepEqual(judged.map((j) => j.outcome), ["pass", "fail", "pass"]);
});

test("a classifier that returns the wrong number of answers is a defect, not a verdict", async () => {
	const classifier: Classifier = { ask: async () => [] };
	await assert.rejects(runPack(pack, items(2), { classifier }), (e: ExitError) => e.code === EXIT.badPack);
});

test("PDEX_CLASSIFIER names the adapter: a path loads that module", async () => {
	const fake = join(import.meta.dirname, "fixtures", "fake-classifier.ts");
	await withEnv({ TYPESAFE_API_KEY: undefined, PERPLEXITY_API_KEY: undefined, PDEX_CLASSIFIER: fake, FAKE_CLASSIFIER_CHOICE: "bad" }, async () => {
		const judged = await runPack(pack, items(2), { root });
		assert.deepEqual(judged.map((j) => j.outcome), ["fail", "fail"]);
	});
});

test("an answer that is not an object is a defect naming its position, and only the valid answer is kept", async () => {
	const valid = { verdict: { type: "choice", choice: "good", confidence: 0.9, probabilities: {} } };
	for (const bad of [null, undefined, true]) {
		const cacheDir = mkdtempSync(join(tmpdir(), "validate-cache-"));
		const classifier: Classifier = { ask: async () => [valid, bad as never] };
		await assert.rejects(
			runPack(pack, items(2), { classifier, cacheDir }),
			(e: ExitError) => e.code === EXIT.badPack && /answer 2 of 2/.test(e.message),
			String(bad),
		);
		assert.deepEqual(readCached(cacheDir, pack, cacheKey(pack, { i: 0 }, pack.model)), valid, `${String(bad)}: the valid answer is kept`);
		assert.equal(readCached(cacheDir, pack, cacheKey(pack, { i: 1 }, pack.model)), null, `${String(bad)}: the bad answer is not`);
	}
});

test("an error from creating the classifier takes the route of an error from asking it", async () => {
	const dir = mkdtempSync(join(tmpdir(), "validate-adapter-"));
	const throwing = join(dir, "throwing.mjs");
	writeFileSync(throwing, `export const adapter = { missing: "nothing", create() { throw new Error("cannot build"); } };\n`);
	await withEnv({ PDEX_CLASSIFIER: throwing }, async () => {
		await assert.rejects(runPack(pack, items(2), { root }), (e: ExitError) => e.code === EXIT.apiFailed && /cannot build/.test(e.message));
		const judged = await runPack(pack, items(2), { root, soft: true });
		assert.ok(judged.every((j) => j.outcome === "unverified"), "an unchecked item is never pass");
		assert.match(judged[0]!.detail, /cannot build/);
	});
});

test("an adapter that cannot be loaded is a usage error, never unverified", async () => {
	for (const name of ["no-such-adapter", "Bad Name", "/nope/missing.ts"])
		await withEnv({ PDEX_CLASSIFIER: name }, async () => {
			await assert.rejects(runPack(pack, items(1), { root }), (e: ExitError) => e.code === EXIT.usage, name);
		});
});

test("a stubbed round trip judges every item, in input order", async () => {
	let calls = 0;
	const judged = await runPack(pack, items(5), {
		root, apiKey: "k",
		fetch: async () => { calls++; return ok("good"); },
	});
	assert.equal(calls, 5);
	assert.deepEqual(judged.map((j) => j.id), ["i0", "i1", "i2", "i3", "i4"]);
	assert.ok(judged.every((j) => j.outcome === "pass"));
});

test("concurrency is capped", async () => {
	let inFlight = 0;
	let peak = 0;
	await runPack(pack, items(12), {
		root, apiKey: "k",
		concurrency: 3,
		fetch: async () => {
			peak = Math.max(peak, ++inFlight);
			await new Promise((r) => setTimeout(r, 5));
			inFlight--;
			return ok("good");
		},
	});
	assert.ok(peak <= 3, `peak in flight was ${peak}, expected at most 3`);
});

test("an item code already settled costs no request", async () => {
	const decided: Item[] = [{ id: "d", where: "w", claim: "c", state: null, decided: { outcome: "fail", label: "no such file", detail: "gone" } }];
	let calls = 0;
	const judged = await runPack(pack, decided, { root, apiKey: "k", fetch: async () => { calls++; return ok("good"); } });
	assert.equal(calls, 0);
	assert.equal(judged[0]!.outcome, "fail");
});

test("TypeSafe is sent the pack's model, the state and the questions, and its answers come back untouched", async () => {
	await withEnv({ TYPESAFE_BASE_URL: undefined }, async () => {
		const seen: { url: string; init?: RequestInit }[] = [];
		const untyped = { verdict: { choice: "good", confidence: 0.9 } };
		const c = typesafe.create({
			model: pack.model, concurrency: 1, apiKey: "secret-key",
			fetch: async (url, init) => { seen.push({ url, init }); return new Response(JSON.stringify({ answers: untyped }), { status: 200 }); },
		});
		assert.deepEqual(await c!.ask([{ s: 1 }], pack.questions), [untyped]);
		assert.equal(seen[0]!.url, "https://api.typesafe.ai/v1/systemone");
		assert.equal(seen[0]!.init?.method, "POST");
		assert.equal(new Headers(seen[0]!.init?.headers).get("authorization"), "Bearer secret-key");
		assert.deepEqual(JSON.parse(seen[0]!.init?.body as string), { model: pack.model, state: { s: 1 }, questions: pack.questions });
		assert.equal(typesafe.model, undefined, "the cache names TypeSafe's answers by the pack's model");
	});
});

test("a rejected key is reported as a key problem", async () => {
	await assert.rejects(
		runPack(pack, items(1), { root, apiKey: "bad", retry: { maxRetries: 0 }, fetch: async () => new Response("{}", { status: 401 }) }),
		(e: ExitError) => e.code === EXIT.noApiKey && e.message === "TypeSafe rejected the API key in TYPESAFE_API_KEY.",
	);
});

test("a rate limit is reported as a rate limit, after the retries", async () => {
	await assert.rejects(
		runPack(pack, items(1), { root, apiKey: "k", retry: { maxRetries: 0 }, fetch: async () => new Response("{}", { status: 429 }) }),
		(e: ExitError) => e.code === EXIT.apiFailed && /rate limit/i.test(e.message),
	);
});

test("an unreachable endpoint is reported as unreachable", async () => {
	await assert.rejects(
		runPack(pack, items(1), { root, apiKey: "k", retry: { maxRetries: 0, apiConnectionError: false }, fetch: async () => { throw new TypeError("fetch failed"); } }),
		(e: ExitError) => e.code === EXIT.apiFailed,
	);
});

test("an unknown throwable still becomes a named exit, never an unhandled crash", () => {
	const e = toExitError(new Error("weird"));
	assert.equal(e.code, EXIT.apiFailed);
	assert.match(e.message, /weird/);
	assert.equal(toExitError(new ExitError(EXIT.badPack, "kept")).code, EXIT.badPack);
});

test("--soft turns an unreachable service into unverified items, never into a pass", async () => {
	const judged = await runPack(pack, items(3), {
		root, apiKey: "k", soft: true, retry: { maxRetries: 0, apiConnectionError: false },
		fetch: async () => { throw new TypeError("fetch failed"); },
	});
	assert.equal(judged.length, 3);
	assert.ok(judged.every((j) => j.outcome === "unverified"), "an unchecked item is never pass");
	assert.match(judged[0]!.detail, /handle this one yourself/);
	assert.ok(!/Export it and re-run/.test(judged[0]!.detail), "the hard-fail advice is wrong under --soft");
});

test("--soft covers a missing key too", async () => {
	await withEnv({ TYPESAFE_API_KEY: undefined, PERPLEXITY_API_KEY: undefined }, async () => {
		const judged = await runPack(pack, items(2), { root, soft: true });
		assert.ok(judged.every((j) => j.outcome === "unverified"));
	});
});

test("--soft never hides a defect in this tool: a bad answer still throws", async () => {
	await assert.rejects(
		runPack(pack, items(1), {
			root, apiKey: "k", soft: true,
			fetch: async () => new Response(JSON.stringify({ model: "m", answers: { verdict: { type: "noul", noul: 0.5 } }, usage: { input_tokens: 1, output_tokens: 1 } }), { status: 200, headers: { "content-type": "application/json" } }),
		}),
		/did not return a choice/,
	);
});

test("a decided item is still decided under --soft", async () => {
	const decided: Item[] = [{ id: "d", where: "w", claim: "c", state: null, decided: { outcome: "fail", label: "no such file", detail: "gone" } }];
	const judged = await runPack(pack, decided, { root, soft: true, apiKey: "k", retry: { maxRetries: 0, apiConnectionError: false }, fetch: async () => { throw new TypeError("fetch failed"); } });
	assert.equal(judged[0]!.outcome, "fail");
});

const freshCache = () => mkdtempSync(join(tmpdir(), "validate-cache-"));

test("an unchanged item reuses its answer: a re-run asks nothing and gives the same verdict", async () => {
	const cacheDir = freshCache();
	let calls = 0;
	const fetch = async () => { calls++; return ok(calls % 2 ? "good" : "bad"); };
	const first = await runPack(pack, items(3), { root, apiKey: "k", cacheDir, fetch });
	const stats = { reused: 0, asked: 0 };
	const second = await runPack(pack, items(3), { root, apiKey: "k", cacheDir, fetch, stats });
	assert.equal(calls, 3);
	assert.deepEqual(stats, { reused: 3, asked: 0, kept: ["i0", "i1", "i2"] });
	assert.deepEqual(second.map((j) => j.outcome), first.map((j) => j.outcome));
});

test("a changed state is asked again; the unchanged ones are not", async () => {
	const cacheDir = freshCache();
	let calls = 0;
	const fetch = async () => { calls++; return ok("good"); };
	await runPack(pack, items(3), { root, apiKey: "k", cacheDir, fetch });
	const edited = items(3).map((i, n) => (n === 1 ? { ...i, state: { i: "edited" } } : i));
	await runPack(pack, edited, { root, apiKey: "k", cacheDir, fetch });
	assert.equal(calls, 4);
});

test("a cached answer is gated by today's floor, not the floor it was asked under", async () => {
	const cacheDir = freshCache();
	await runPack(pack, items(1), { root, apiKey: "k", cacheDir, fetch: async () => ok("good", 0.55) });
	const stricter = { ...pack, minConfidence: 0.7 };
	const judged = await runPack(stricter, items(1), { root, cacheDir, fetch: async () => { throw new Error("must not be asked"); } });
	assert.equal(judged[0]!.outcome, "review");
});

test("a different model or question is a different answer, never a cache hit", async () => {
	const cacheDir = freshCache();
	let calls = 0;
	const fetch = async () => { calls++; return ok("good"); };
	await runPack(pack, items(1), { root, apiKey: "k", cacheDir, fetch });
	await runPack({ ...pack, model: "jev-9.9.9" }, items(1), { root, apiKey: "k", cacheDir, fetch });
	await runPack({ ...pack, questions: { verdict: { type: "choice", instructions: "q2", criteria: { good: "g", bad: "b" } } } }, items(1), { root, apiKey: "k", cacheDir, fetch });
	assert.equal(calls, 3);
});

test("an answer the gate rejects is never kept, so it cannot fail every later run", async () => {
	const cacheDir = freshCache();
	const bad = async () => new Response(JSON.stringify({ model: "m", answers: { verdict: { type: "noul", noul: 0.5 } }, usage: { input_tokens: 1, output_tokens: 1 } }), { status: 200, headers: { "content-type": "application/json" } });
	await assert.rejects(runPack(pack, items(1), { root, apiKey: "k", cacheDir, fetch: bad }), /did not return a choice/);
	let calls = 0;
	await runPack(pack, items(1), { root, apiKey: "k", cacheDir, fetch: async () => { calls++; return ok("good"); } });
	assert.equal(calls, 1);
});

const WRONG_SHAPES = [
	["no answers field", { result: [1, 2] }, /answer 3 of 4 \(item i2\) is not an object/],
	["an answer of no type", { answers: { verdict: "yes" } }, /did not return a choice/],
] as const;
for (const [what, body, error] of WRONG_SHAPES)
	test(`a 200 with ${what} exits 6 and keeps the answers received before it, so the next run asks only the rest`, async () => {
		const cacheDir = freshCache();
		let calls = 0;
		const fetch = async () => (++calls <= 2 ? ok("good") : new Response(JSON.stringify(body), { status: 200, headers: { "content-type": "application/json" } }));
		await assert.rejects(runPack(pack, items(4), { root, apiKey: "k", cacheDir, concurrency: 1, fetch }), (e: ExitError) => e.code === EXIT.badPack && error.test(e.message));
		const stats: RunStats = { reused: 0, asked: 0 };
		await runPack(pack, items(4), { root, apiKey: "k", cacheDir, fetch: async () => ok("good"), stats });
		assert.deepEqual(stats, { reused: 2, asked: 2, kept: ["i0", "i1"] });
	});

test("with every answer cached, no key is needed and no request is made", async () => {
	const cacheDir = freshCache();
	await runPack(pack, items(2), { root, apiKey: "k", cacheDir, fetch: async () => ok("good") });
	await withEnv({ TYPESAFE_API_KEY: undefined, PERPLEXITY_API_KEY: undefined }, async () => {
		const judged = await runPack(pack, items(2), { root, cacheDir });
		assert.ok(judged.every((j) => j.outcome === "pass"));
	});
});

test("a classifier that returns more answers than items is a defect, not a verdict", async () => {
	const answer = { verdict: { type: "choice", choice: "good", confidence: 0.9, probabilities: {} } };
	const classifier: Classifier = { ask: async () => [answer, answer, answer] };
	await assert.rejects(runPack(pack, items(2), { classifier }), (e: ExitError) => e.code === EXIT.badPack);
});

const DECIDER = "https://api.perplexity.ai/v1/decisions";
const DECIDER_MODEL = "pplx-decider-v1.3";

/** A decider stand-in answering `choice` for every state, recording each URL it was sent to. */
function decider(choice: string) {
	const urls: string[] = [];
	const fetch = async (url: string) => {
		urls.push(url);
		return new Response(JSON.stringify({ answers: { verdict: { choice, confidence: 0.95, probabilities: {} } } }), { status: 200 });
	};
	return { urls, fetch };
}

for (const [what, value] of [["unset", undefined], ["empty", ""]] as const)
	test(`with no config and PDEX_CLASSIFIER ${what}, the run asks decider`, async () => {
		await withEnv({ PDEX_CLASSIFIER: value, PERPLEXITY_API_KEY: undefined }, async () => {
			const d = decider("good");
			const judged = await runPack(pack, items(1), { root, fetch: d.fetch as never });
			assert.equal(judged[0]!.outcome, "pass");
			assert.deepEqual(d.urls, [DECIDER]);
		});
	});

test("a TypeSafe answer keeps its key: the model, the questions and the state, hashed as before", async () => {
	const key = "8ed86935eb5b3bae1461adaa25b7aa0b3bd1eee8793bb1e6526b208adc3b3d76";
	assert.equal(cacheKey(pack, { i: 0 }, pack.model), key);
	const cacheDir = freshCache();
	await runPack(pack, items(1), { root, apiKey: "k", cacheDir, fetch: async () => ok("good") });
	assert.ok(readCached(cacheDir, pack, key), "a TypeSafe run keeps its answer under that key");
});

test("a decider run neither reads an answer kept under the pack's model nor writes under that key", async () => {
	await withEnv({ PDEX_CLASSIFIER: "decider", PERPLEXITY_API_KEY: undefined }, async () => {
		const cacheDir = freshCache();
		const state = items(1)[0]!.state;
		const jev = { verdict: { type: "choice", choice: "bad", confidence: 0.95, probabilities: {} } };
		writeCached(cacheDir, pack, cacheKey(pack, state, pack.model), jev);
		const d = decider("good");
		const stats: RunStats = { reused: 0, asked: 0 };
		const judged = await runPack(pack, items(1), { root, cacheDir, fetch: d.fetch as never, stats });
		assert.equal(judged[0]!.outcome, "pass");
		assert.equal(d.urls.length, 1);
		assert.deepEqual(stats, { reused: 0, asked: 1, kept: [] });
		assert.deepEqual(readCached(cacheDir, pack, cacheKey(pack, state, pack.model)), jev);
		assert.equal((readCached(cacheDir, pack, cacheKey(pack, state, DECIDER_MODEL))?.verdict as { choice?: string })?.choice, "good");
	});
});

test("with the cache on, the config is read even when every item is cached", async () => {
	const cacheDir = freshCache();
	await runPack(pack, items(1), { root, apiKey: "k", cacheDir, fetch: async () => ok("good") });
	await assert.rejects(runPack(pack, items(1), { cacheDir, root: join(root, "gone") }), (e: ExitError) => e.code === EXIT.inputUnreadable);
});

test("--soft softens a rejected key too: unverified items, never a thrown stop", async () => {
	await withEnv({ TYPESAFE_API_KEY: undefined, PERPLEXITY_API_KEY: undefined, PDEX_CLASSIFIER: "typesafe" }, async () => {
		const judged = await runPack(pack, items(2), {
			root, apiKey: "bad", soft: true, retry: { maxRetries: 0 },
			fetch: async () => new Response("{}", { status: 401 }),
		});
		assert.ok(judged.every((j) => j.outcome === "unverified"), "an unchecked item is never pass");
		assert.match(judged[0]!.detail, /rejected the API key/);
	});
});

test("with no classifier configured, an item with a kept answer is still judged from it", async () => {
	await withEnv({ TYPESAFE_API_KEY: undefined, PERPLEXITY_API_KEY: undefined, PDEX_CLASSIFIER: "typesafe" }, async () => {
		const cacheDir = freshCache();
		await runPack(pack, items(1), { root, apiKey: "k", cacheDir, fetch: async () => ok("good") });
		const judged = await runPack(pack, items(2), { root, cacheDir });
		assert.equal(judged[0]!.outcome, "pass");
		assert.equal(judged[1]!.outcome, "unverified");
	});
});

test("an adapter whose missing is not a string is a usage error", async () => {
	const dir = mkdtempSync(join(tmpdir(), "validate-adapter-"));
	const bad = join(dir, "bad-missing.mjs");
	writeFileSync(bad, `export const adapter = { missing: 5, create() { return null; } };\n`);
	await withEnv({ PDEX_CLASSIFIER: bad }, async () => {
		await assert.rejects(runPack(pack, items(1), { root }), (e: ExitError) => e.code === EXIT.usage && /missing/.test(e.message));
	});
});

test("an injected fetch needs no key: the run is judged, not unverified", async () => {
	await withEnv({ TYPESAFE_API_KEY: undefined, PERPLEXITY_API_KEY: undefined, PDEX_CLASSIFIER: "typesafe" }, async () => {
		const stats: RunStats = { reused: 0, asked: 0 };
		const judged = await runPack(pack, items(1), { root, stats, fetch: async () => ok("good") });
		assert.equal(judged[0]!.outcome, "pass");
		assert.equal(stats.missing, undefined);
	});
});

test("the key passed in the options wins over the environment's", async () => {
	await withEnv({ TYPESAFE_API_KEY: "env-key", PDEX_CLASSIFIER: "typesafe" }, async () => {
		const seen: string[] = [];
		const fetch = async (input: unknown, init?: RequestInit) => {
			const h = new Headers(init?.headers ?? (input as Request).headers);
			seen.push([...h.values()].join("|"));
			return ok("good");
		};
		await runPack(pack, items(1), { root, apiKey: "opt-key", fetch: fetch as never });
		assert.equal(seen.length, 1);
		assert.match(seen[0]!, /opt-key/);
		assert.doesNotMatch(seen[0]!, /env-key/);
	});
});

test("a timeout is reported as a failed call (exit 5), never as a rejected key", async (t) => {
	t.mock.timers.enable({ apis: ["setTimeout"] });
	// The adapter's 20 s timer aborts the request; a fetch that waits for the abort lets the mock clock fire it.
	const hang = (_input: unknown, init?: RequestInit) =>
		new Promise<Response>((_, reject) => {
			init?.signal?.addEventListener("abort", () => reject(Object.assign(new Error("aborted"), { name: "AbortError" })));
			queueMicrotask(() => t.mock.timers.tick(20_000));
		});
	await assert.rejects(
		runPack(pack, items(1), { root, apiKey: "k", retry: { maxRetries: 0 }, fetch: hang as never }),
		(e: ExitError) => e.code === EXIT.apiFailed && /timed out/.test(e.message),
	);
});

const FAILING = join(import.meta.dirname, "fixtures", "failing-classifier.ts");
const FAILURES = [
	[String(EXIT.noApiKey), "KEY REJECTED: Stub rejected the API key in STUB_API_KEY."],
	[String(EXIT.apiFailed), "CLASSIFIER UNREACHABLE: Stub request failed after 3 attempts: status 503"],
	["throw", "CLASSIFIER ERROR: Stub crashed"],
] as const;
const escaped = (s: string) => s.replace(/[.*+?^${}()|[\]\\]/g, "\\$&");
/** The failure line, then the hand-over line for `n` items, capturing the hand-over file. */
const failedThenHanded = (failure: string, n: number) =>
	new RegExp(`^${escaped(failure)}\\nHANDED OVER: ${n} items for an agent to answer are in (\\S+\\.json); write the answers to \\S+ and run the same command again with --answers \\S+\\n$`);

/** A CLI run in `project` whose classifier fails with `code`, an exit or `throw`; the hand-over goes under a fresh TMPDIR. */
function failingRun(code: string, args: string[], project: string, cache?: string) {
	const tmp = realpathSync(mkdtempSync(join(tmpdir(), "validate-failing-")));
	const log = join(tmp, "asks.log");
	const r = runCli(args, {
		cwd: project,
		env: { PDEX_CLASSIFIER: FAILING, FAILING_CLASSIFIER_EXIT: code, FAILING_CLASSIFIER_LOG: log, TMPDIR: tmp },
		...(cache ? { cache } : {}),
	});
	return { ...r, tmp, asks: existsSync(log) ? readFileSync(log, "utf8").split("\n").filter(Boolean).length : 0, outFile: existsSync(join(project, "out.json")) };
}

for (const [code, failure] of FAILURES)
	for (const extra of [[], ["--soft"], ["--json"], ["--soft", "--json"]]) {
		const json = extra.includes("--json");
		test(`a classifier failing with ${code} ${extra.join(" ")}: the failure line, then the hand-over line ${json ? "on stderr" : "on stdout"}, exit 9`, () => {
			const r = failingRun(code, ["citations", "doc.md", ...extra, "--out", "out.json"], unchangedProject());
			assert.equal(r.code, EXIT.handedOver, r.err + r.out);
			const said = (json ? r.err : r.out).match(failedThenHanded(failure, 1 + 4));
			assert.ok(said, json ? r.err : r.out);
			assert.equal(json ? r.out : r.err, "");
			const file = said[1]!;
			assert.ok(file.startsWith(`${r.tmp}/`), file);
			assert.equal((JSON.parse(readFileSync(file, "utf8")) as { items: unknown[] }).items.length, 1 + 4, "the unasked citation and the four controls");
			assert.equal(r.asks, 1);
			assert.equal(r.outFile, false);
			assert.deepEqual(r.requests, []);
			assert.deepEqual(r.cache, {});
		});
	}

test("a rejected key is tried again on the next run, and answers kept earlier are not handed over", () => {
	const p = unchangedProject();
	writeFileSync(join(p, "doc2.md"), "Closed at `src/app.ts:3`.\nThe timeout is set at `src/app.ts:99`.\n");
	const cache = mkdtempSync(join(tmpdir(), "validate-cache-"));
	// The fake keeps the controls' answers under the pack's model, which the failing adapter asks too.
	runCli(["citations", "doc.md"], { cwd: p, cache, env: { PDEX_CLASSIFIER: FAKE } });
	for (const run of [1, 2]) {
		const r = failingRun(String(EXIT.noApiKey), ["citations", "doc2.md"], p, cache);
		assert.equal(r.code, EXIT.handedOver, `run ${run}: ${r.err}`);
		assert.match(r.out, failedThenHanded(FAILURES[0][1], 1), `run ${run}`);
		assert.equal(r.asks, 1, `run ${run} asks the classifier again`);
	}
});

test("answers received before a rejected key are kept: the hand-over leaves them out, and the next run does not ask them", () => {
	const p = unchangedProject();
	const cache = mkdtempSync(join(tmpdir(), "validate-cache-"));
	const tmp = realpathSync(mkdtempSync(join(tmpdir(), "validate-partial-")));
	const typesafeRun = (args: string[], env: Record<string, string> = {}) =>
		runCli(["citations", "doc.md", "--concurrency", "1", ...args], { cwd: p, cache, env: { PDEX_CLASSIFIER: "typesafe", TYPESAFE_API_KEY: "k", TMPDIR: tmp, ...env } });
	const failed = typesafeRun([], { FETCH_STUB_REJECT_AFTER: "1" });
	assert.equal(failed.code, EXIT.handedOver, failed.err + failed.out);
	assert.equal(failed.requests.length, 2, "one answered, then the rejected key");
	assert.equal(Object.keys(failed.cache).length, 1, "the answer received before the failure is kept");
	const said = failed.out.match(failedThenHanded("KEY REJECTED: TypeSafe rejected the API key in TYPESAFE_API_KEY.", 4));
	assert.ok(said, failed.out);
	const doc = JSON.parse(readFileSync(said[1]!, "utf8")) as { items: { id: string }[] };
	const answers = said[1]!.replace(/\.json$/, ".answers.json");
	const one = { verdict: { choice: "verified", certainty: "certain" } };
	writeFileSync(answers, JSON.stringify({ answers: Object.fromEntries(doc.items.map(({ id }) => [id, one])) }));
	const answered = typesafeRun(["--answers", answers]);
	assert.notEqual(answered.code, EXIT.badAnswers, `an answers file holding the handed-over items is the whole set: ${answered.err}`);
	assert.deepEqual(answered.requests, []);
	const next = typesafeRun([]);
	assert.equal(next.requests.length, 4, "the next run asks only what the failed run left unanswered");
});

test("a fallback after a failure is asked only the items the classifier had not answered", async () => {
	const cacheDir = freshCache();
	const seen: unknown[][] = [];
	const answer = { verdict: { type: "choice", choice: "bad", confidence: 0.95, probabilities: {} } };
	const fallback: Classifier = { ask: async (states) => { seen.push([...states]); return states.map(() => answer); } };
	let calls = 0;
	const fetch = async () => (++calls <= 2 ? ok("good") : new Response("{}", { status: 401 }));
	const judged = await runPack(pack, items(4), { root, apiKey: "k", cacheDir, fallback, concurrency: 1, fetch });
	assert.deepEqual(seen, [[{ i: 2 }, { i: 3 }]]);
	assert.deepEqual(judged.map((j) => j.outcome), ["pass", "pass", "fail", "fail"]);
	assert.ok(readCached(cacheDir, pack, cacheKey(pack, { i: 1 }, pack.model)), "an answer received before the failure is kept");
});

test("an error the classifier throws that is no ExitError hands over labelled CLASSIFIER ERROR, never CLASSIFIER UNREACHABLE", async () => {
	const fallback: Classifier = { ask: async () => { throw new ExitError(EXIT.handedOver, "HANDED OVER: 1 items"); } };
	const dir = mkdtempSync(join(tmpdir(), "validate-adapter-"));
	const throwing = join(dir, "throwing.mjs");
	writeFileSync(throwing, `export const adapter = { missing: "nothing", create: () => ({ ask: async () => { throw new TypeError("x is not a function"); } }) };\n`);
	await withEnv({ PDEX_CLASSIFIER: throwing }, async () => {
		await assert.rejects(runPack(pack, items(1), { root, fallback }), (e: ExitError) => e.code === EXIT.handedOver && e.message === "CLASSIFIER ERROR: x is not a function\nHANDED OVER: 1 items");
	});
});

const handedOver: Classifier = { ask: async () => { throw new ExitError(EXIT.handedOver, "HANDED OVER: 1 items"); } };
const LABELLED_REPLIES = [
	["a 401", () => new Response("{}", { status: 401 }), "KEY REJECTED: TypeSafe rejected the API key in TYPESAFE_API_KEY."],
	["a 503 after the retries", () => new Response("{}", { status: 503 }), "CLASSIFIER UNREACHABLE: TypeSafe request failed after 1 attempt: status 503"],
	["a 400", () => new Response(JSON.stringify({ error: { message: "bad questions" } }), { status: 400 }), "CLASSIFIER ERROR: TypeSafe request failed with status 400: bad questions"],
	["a 501", () => new Response("{}", { status: 501 }), "CLASSIFIER ERROR: TypeSafe request failed with status 501"],
	["a 200 whose body is not JSON", () => new Response("<html>", { status: 200 }), "CLASSIFIER ERROR: TypeSafe returned a body that is not JSON"],
] as const;
for (const [what, reply, line] of LABELLED_REPLIES)
	test(`${what} hands over under the line ${line.slice(0, line.indexOf(":"))}`, async () => {
		await assert.rejects(
			runPack(pack, items(1), { root, apiKey: "k", retry: { maxRetries: 0 }, fallback: handedOver, fetch: async () => reply() }),
			(e: ExitError) => e.code === EXIT.handedOver && e.message === `${line}\nHANDED OVER: 1 items`,
		);
	});

test("--help: every classifier failure hands over, and --soft softens none", () => {
	const help = runCli(["--help"], { cwd: tmpdir() }).out;
	const soft = help.slice(help.indexOf("\n  --soft "), help.indexOf("\n  --concurrency "));
	assert.doesNotMatch(soft, /rejects its key/);
	assert.match(soft, /a rejected key,\s+an\s+unreachable\s+classifier\s+or\s+a\s+classifier\s+error\s+hands\s+over\s+under\s+--soft\s+too/);
	const handOver = help.slice(help.indexOf("\nHand-over\n"), help.indexOf("\nControls\n"));
	assert.match(handOver, /KEY REJECTED: /);
	assert.match(handOver, /CLASSIFIER UNREACHABLE: /);
	assert.match(handOver, /CLASSIFIER ERROR: /);
	assert.match(handOver, /an answer the classifier gave before it failed is kept/);
});
