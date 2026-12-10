/**
 * A classifier adapter whose every ask fails with the exit FAILING_CLASSIFIER_EXIT names, or throws a
 * plain Error when it is `throw`; each ask adds a line to FAILING_CLASSIFIER_LOG.
 */
import { appendFileSync } from "node:fs";
import type { Adapter } from "../../classifier.ts";
import { EXIT, ExitError } from "../../types.ts";

const MESSAGES: Record<number, string> = {
	[EXIT.noApiKey]: "Stub rejected the API key in STUB_API_KEY.",
	[EXIT.apiFailed]: "Stub request failed after 3 attempts: status 503",
};

export const adapter: Adapter = {
	missing: "STUB_API_KEY is not set",
	create: () => ({
		ask: async () => {
			if (process.env.FAILING_CLASSIFIER_LOG) appendFileSync(process.env.FAILING_CLASSIFIER_LOG, "ask\n");
			if (process.env.FAILING_CLASSIFIER_EXIT === "throw") throw new Error("Stub crashed");
			const code = Number(process.env.FAILING_CLASSIFIER_EXIT);
			throw new ExitError(code, MESSAGES[code] ?? `exit ${code}`);
		},
	}),
};
