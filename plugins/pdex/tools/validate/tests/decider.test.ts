/** The Decider adapter against an injected fetch: request, answer shapes, failures, retries. */
import { test } from "node:test";
import assert from "node:assert/strict";
import { adapter } from "../adapters/decider.ts";
import type { AdapterOptions, Classifier, Questions } from "../classifier.ts";
import { EXIT, ExitError } from "../types.ts";

const questions: Questions = {
	who: { type: "choice", instructions: { task: "who owns it" }, criteria: { owner: "o", engineer: "e" } },
	fine: { type: "noul", instructions: "is it fine" },
};

type Fetch = NonNullable<AdapterOptions["fetch"]>;
const json = (status: number, body: unknown, headers: Record<string, string> = {}) =>
	new Response(JSON.stringify(body), { status, headers: { "content-type": "application/json", ...headers } });
const ok = (answers: unknown) => json(200, { model: "pplx-decider-v1.3", answers, usage: { input_tokens: 199, output_tokens: 1 } });
const choice = { type: "choice", choice: "engineer", confidence: 0.99, probabilities: { owner: 0.004, engineer: 0.996 } };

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

function make(fetch: Fetch, extra: Partial<AdapterOptions> = {}): Classifier {
	const c = adapter.create({ model: "jev-1.13.0", concurrency: 8, apiKey: "secret-key", fetch, retry: { maxAttempts: 3, baseDelayMs: 1 }, ...extra });
	assert.ok(c, "a classifier is created");
	return c;
}
const ask = (fetch: Fetch, extra: Partial<AdapterOptions> = {}) => make(fetch, extra).ask([{ s: 1 }], questions);

test("the request goes to the decisions endpoint with the key, the fixed model, the state and the questions unchanged", async () => {
	const seen: { url: string; init?: RequestInit }[] = [];
	await ask(async (url, init) => { seen.push({ url, init }); return ok({ who: choice }); });
	assert.equal(seen.length, 1);
	assert.equal(seen[0]!.url, "https://api.perplexity.ai/v1/decisions");
	assert.equal(seen[0]!.init?.method, "POST");
	const headers = new Headers(seen[0]!.init?.headers);
	assert.equal(headers.get("authorization"), "Bearer secret-key");
	assert.equal(headers.get("content-type"), "application/json");
	assert.ok(seen[0]!.init?.signal, "the request carries a timeout signal");
	assert.deepEqual(JSON.parse(seen[0]!.init?.body as string), { model: "pplx-decider-v1.3", state: { s: 1 }, questions });
});

test("one request per state, answers in input order", async () => {
	let calls = 0;
	const answers = await make(async (_u, init) => {
		calls++;
		const s = (JSON.parse(init?.body as string) as { state: { s: number } }).state.s;
		return ok({ fine: s / 10 });
	}).ask([{ s: 1 }, { s: 2 }, { s: 3 }], questions);
	assert.equal(calls, 3);
	assert.deepEqual(answers.map((a) => (a.fine as { noul: number }).noul), [0.1, 0.2, 0.3]);
});

test("choice and noul answers pass through unchanged", async () => {
	const noul = { type: "noul", noul: 0.0033 };
	const [a] = await ask(async () => ok({ who: choice, fine: noul }));
	assert.deepEqual(a, { who: choice, fine: noul });
});

test("a bare number becomes a noul answer of the question's type", async () => {
	const [a] = await ask(async () => ok({ fine: 0.42 }));
	assert.deepEqual(a, { fine: { type: "noul", noul: 0.42 } });
});

test("an answer object without a type gets the question's type", async () => {
	const { type: _, ...untyped } = choice;
	const [a] = await ask(async () => ok({ who: untyped }));
	assert.deepEqual(a, { who: choice });
});

test("401 is a key problem, and the key is never in the message", async () => {
	await assert.rejects(
		ask(async () => json(401, { error: { message: "Invalid API key provided. secret-key", type: "invalid_api_key", code: 401 } })),
		(e: ExitError) => e.code === EXIT.noApiKey && /rejected the API key in PERPLEXITY_API_KEY/.test(e.message) && !e.message.includes("secret-key"),
	);
});

test("another status fails at once, naming the status and the body's message without the key", async () => {
	let calls = 0;
	await assert.rejects(
		ask(async () => { calls++; return json(400, { error: { message: "bad questions for secret-key" } }); }),
		(e: ExitError) => e.code === EXIT.apiFailed && /400/.test(e.message) && /bad questions/.test(e.message) && !e.message.includes("secret-key"),
	);
	assert.equal(calls, 1);
});

test("429 with Retry-After: 0 is retried and the next 200 answers", async () => {
	let calls = 0;
	const started = Date.now();
	const [a] = await ask(async () => (++calls === 1 ? json(429, {}, { "retry-after": "0" }) : ok({ who: choice })), { retry: { maxAttempts: 2, baseDelayMs: 3000 } });
	assert.ok(Date.now() - started < 1500, "the wait follows Retry-After, not the backoff");
	assert.equal(calls, 2);
	assert.deepEqual(a, { who: choice });
});

test("a persistent 429 fails after maxAttempts calls, naming the status", async () => {
	let calls = 0;
	await assert.rejects(
		ask(async () => { calls++; return json(429, {}); }),
		(e: ExitError) => e.code === EXIT.apiFailed && /429/.test(e.message),
	);
	assert.equal(calls, 3);
});

for (const status of [500, 502, 503, 504]) {
	test(`a ${status} is retried`, async () => {
		let calls = 0;
		await ask(async () => (++calls === 1 ? json(status, {}) : ok({ who: choice })));
		assert.equal(calls, 2);
	});
}

for (const status of [501, 505]) {
	test(`a ${status} fails at once as an answered error, naming the status`, async () => {
		let calls = 0;
		await assert.rejects(
			ask(async () => { calls++; return json(status, { error: { message: "not supported" } }); }),
			(e: ExitError) => e.code === EXIT.apiFailed && e.answered && e.message.includes(String(status)) && /not supported/.test(e.message),
		);
		assert.equal(calls, 1);
	});
}

test("a fetch that throws is retried, then fails naming the cause", async () => {
	let calls = 0;
	await assert.rejects(
		ask(async () => { calls++; throw new TypeError("fetch failed", { cause: new Error("ECONNREFUSED") }); }),
		(e: ExitError) => e.code === EXIT.apiFailed && /ECONNREFUSED/.test(e.message),
	);
	assert.equal(calls, 3);
});

test("a missing key without an injected fetch creates no classifier", async () => {
	await withEnv({ PERPLEXITY_API_KEY: undefined }, async () => {
		assert.equal(adapter.create({ model: "m", concurrency: 1 }), null);
		assert.equal(adapter.missing, "PERPLEXITY_API_KEY is not set");
	});
});

test("the adapter names the model it asks", () => {
	assert.equal(adapter.model, "pplx-decider-v1.3");
});
