/** Classifier adapter for Perplexity's Decider, one decisions call per state. */
import type { Adapter } from "../classifier.ts";
import { httpClassifier } from "../request.ts";

const MODEL = "pplx-decider-v1.3";

export const adapter: Adapter = {
	missing: "PERPLEXITY_API_KEY is not set",
	model: MODEL,
	create(opts) {
		const apiKey = opts.apiKey ?? process.env.PERPLEXITY_API_KEY;
		// An injected fetch is the tests' stand-in for the service, so it needs no key.
		if (!apiKey && !opts.fetch) return null;
		return httpClassifier(
			{ name: "Perplexity", endpoint: "https://api.perplexity.ai/v1/decisions", model: MODEL, keyVariable: "PERPLEXITY_API_KEY", typeAnswers: true },
			{
				apiKey,
				fetch: opts.fetch,
				concurrency: opts.concurrency,
				maxAttempts: (opts.retry?.maxAttempts as number | undefined) ?? 4,
				baseDelayMs: (opts.retry?.baseDelayMs as number | undefined) ?? 1000,
			},
		);
	},
};
