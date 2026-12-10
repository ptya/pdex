// A classifier adapter whose service rejects the key, as the real adapters report an HTTP 401.
// ExitError comes from the running validator's own types.ts, so the validator recognises it.
import { realpathSync } from "node:fs";
import { pathToFileURL } from "node:url";

const { EXIT, ExitError } = await import(new URL("./types.ts", pathToFileURL(realpathSync(process.argv[1]))).href);

export const adapter = {
	missing: "PERPLEXITY_API_KEY is not set",
	create: () => ({
		ask: async () => {
			throw new ExitError(EXIT.noApiKey, "Perplexity rejected the API key in PERPLEXITY_API_KEY.");
		},
	}),
};
