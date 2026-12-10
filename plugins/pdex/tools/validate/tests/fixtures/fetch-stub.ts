/**
 * Loaded with `node --import` ahead of the CLI: replaces the global fetch, so no request leaves
 * the machine, answers each request the way fake-classifier.ts does, and appends one line per
 * request to the file FETCH_STUB_LOG names. The file is created on load, so a test can tell a
 * run that sent nothing from a run where the stub never loaded.
 */
import { appendFileSync } from "node:fs";

const log = process.env.FETCH_STUB_LOG;
if (!log) throw new Error("fetch-stub: FETCH_STUB_LOG is not set");
appendFileSync(log, "");

type Question = { type: string; criteria?: Record<string, string> };

function answer(q: Question): unknown {
	if (q.type === "choice") {
		const choice = Object.keys(q.criteria ?? {})[0] ?? "";
		return { type: "choice", choice, confidence: 0.99, probabilities: { [choice]: 0.99 } };
	}
	if (q.type === "noul") return { type: "noul", noul: 1 };
	return { type: q.type };
}

globalThis.fetch = async (input: string | URL | Request, init?: RequestInit): Promise<Response> => {
	const body = JSON.parse(String(init?.body ?? "{}")) as { model?: string; state?: unknown; questions?: Record<string, Question> };
	appendFileSync(log, `${init?.method ?? "GET"} ${String(input)} ${JSON.stringify(body.state)}\n`);
	const answers = Object.fromEntries(Object.entries(body.questions ?? {}).map(([id, q]) => [id, answer(q)]));
	return new Response(JSON.stringify({ model: body.model, answers, usage: { input_tokens: 1, output_tokens: 1 } }), {
		status: 200,
		headers: { "content-type": "application/json" },
	});
};
