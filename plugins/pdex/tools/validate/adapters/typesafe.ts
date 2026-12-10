/** Classifier adapter for TypeSafe's Jev, one systemOne call per state. */
import type { Adapter } from "../classifier.ts";
import { httpClassifier } from "../request.ts";

export const adapter: Adapter = {
	missing: "TYPESAFE_API_KEY is not set",
	create(opts) {
		const apiKey = opts.apiKey ?? process.env.TYPESAFE_API_KEY;
		// An injected fetch is the tests' stand-in for the service, so it needs no key.
		if (!apiKey && !opts.fetch) return null;
		const base = (process.env.TYPESAFE_BASE_URL?.trim() || "https://api.typesafe.ai").replace(/\/+$/, "");
		// `maxRetries` counts the calls after the first.
		const retries = opts.retry?.maxRetries as number | undefined;
		return httpClassifier(
			{ name: "TypeSafe", endpoint: `${base}/v1/systemone`, model: opts.model, keyVariable: "TYPESAFE_API_KEY", typeAnswers: false },
			{
				apiKey,
				fetch: opts.fetch,
				concurrency: opts.concurrency,
				maxAttempts: (retries ?? 2) + 1,
				baseDelayMs: (opts.retry?.backoffInitialMs as number | undefined) ?? 500,
			},
		);
	},
};
