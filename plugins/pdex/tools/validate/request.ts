/** The HTTP classifier the adapters share: one POST per state, retried on a timeout, a rate limit, a server error other than 501 and 505, or a lost connection. */
import { EXIT, ExitError } from "./types.ts";
import { mapLimit, type Classifier, type Questions, type Transport } from "./classifier.ts";

const TIMEOUT_MS = 20_000;
const MAX_RETRY_AFTER_MS = 30_000;
// 501 and 505 refuse the request itself, so a retry gets the same reply.
const retried = (status: number) => status === 408 || status === 429 || (status >= 500 && status !== 501 && status !== 505);

export interface Service {
	/** The provider as messages name it. */
	name: string;
	endpoint: string;
	model: string;
	/** The variable a rejected key came from. */
	keyVariable: string;
	/** Give each answer its question's type when the service leaves it out. */
	typeAnswers: boolean;
}

export interface Connection {
	apiKey?: string;
	fetch?: Transport["fetch"];
	concurrency: number;
	maxAttempts: number;
	baseDelayMs: number;
}

export function httpClassifier(service: Service, conn: Connection): Classifier {
	const send = conn.fetch ?? fetch;
	const { apiKey, maxAttempts, baseDelayMs } = conn;
	const { name } = service;
	const redact = (text: string) => (apiKey ? text.split(apiKey).join("[key]") : text);

	async function decide(state: unknown, questions: Questions): Promise<Record<string, unknown>> {
		const body = JSON.stringify({ model: service.model, state, questions });
		for (let attempt = 1; ; attempt++) {
			let failure: string;
			let waitMs: number | null = null;
			const abort = new AbortController();
			// A timer, not AbortSignal.timeout: the tests' mock clock drives it.
			const timer = setTimeout(() => abort.abort(), TIMEOUT_MS);
			try {
				const res = await send(service.endpoint, {
					method: "POST",
					headers: { Authorization: `Bearer ${apiKey ?? ""}`, "Content-Type": "application/json", Accept: "application/json" },
					body,
					signal: abort.signal,
				});
				const text = await res.text();
				if (res.ok) return accept(name, text, questions, service.typeAnswers);
				if (res.status === 401) throw new ExitError(EXIT.noApiKey, `${name} rejected the API key in ${service.keyVariable}.`);
				if (!retried(res.status))
					throw new ExitError(EXIT.apiFailed, redact(`${name} request failed with status ${res.status}${errorMessage(text)}`), { answered: true });
				failure = res.status === 429 ? "rate limit (status 429)" : `status ${res.status}`;
				waitMs = retryAfterMs(res.headers.get("retry-after"));
			} catch (err) {
				if (err instanceof ExitError) throw err;
				failure = abort.signal.aborted ? `timed out after ${TIMEOUT_MS / 1000} s` : redact(describe(err));
			} finally {
				clearTimeout(timer);
			}
			if (attempt >= maxAttempts)
				throw new ExitError(EXIT.apiFailed, `${name} request failed after ${attempt} attempt${attempt === 1 ? "" : "s"}: ${failure}`);
			await new Promise((r) => setTimeout(r, waitMs ?? baseDelayMs * 2 ** (attempt - 1)));
		}
	}

	return {
		ask: (states, questions, onAnswer) =>
			mapLimit(states, conn.concurrency, async (state, n) => {
				const answer = await decide(state, questions);
				onAnswer?.(n, answer);
				return answer;
			}),
	};
}

/** The answers of a 200 body, typed from their questions when `typeAnswers` is set. */
function accept(name: string, text: string, questions: Questions, typeAnswers: boolean): Record<string, unknown> {
	let parsed: { answers?: unknown };
	try {
		parsed = JSON.parse(text);
	} catch {
		throw new ExitError(EXIT.apiFailed, `${name} returned a body that is not JSON`, { answered: true });
	}
	const answers = parsed?.answers;
	// Anything not an object goes back as is: the validators name it as a defect.
	if (!typeAnswers || typeof answers !== "object" || answers === null || Array.isArray(answers)) return answers as Record<string, unknown>;
	const out: Record<string, unknown> = { ...answers };
	for (const [qid, q] of Object.entries(questions)) {
		const a = out[qid];
		if (typeof a === "number") out[qid] = { type: q.type, noul: a };
		else if (typeof a === "object" && a !== null && !Array.isArray(a) && !("type" in a)) out[qid] = { type: q.type, ...a };
	}
	return out;
}

function retryAfterMs(header: string | null): number | null {
	if (header === null || header.trim() === "") return null;
	const seconds = Number(header);
	return Number.isFinite(seconds) && seconds >= 0 ? Math.min(seconds * 1000, MAX_RETRY_AFTER_MS) : null;
}

/** The body's error message as a suffix, or nothing. */
function errorMessage(text: string): string {
	let body: { error?: unknown; message?: unknown; detail?: unknown };
	try {
		body = JSON.parse(text) ?? {};
	} catch {
		return "";
	}
	const { error, message, detail } = body;
	const m =
		(typeof error === "object" && error !== null ? (error as { message?: unknown }).message : error) ??
		message ??
		(Array.isArray(detail) ? detail.map((d: { msg?: unknown }) => d?.msg).filter((x) => typeof x === "string").join("; ") : detail);
	return typeof m === "string" && m ? `: ${m}` : "";
}

function describe(err: unknown): string {
	if (!(err instanceof Error)) return String(err);
	const cause = err.cause instanceof Error ? `: ${err.cause.message}` : "";
	return `${err.message}${cause}`;
}
