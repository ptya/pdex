/** The classifier switched off: it answers nothing, so a run takes the outcome of a missing key. */
import type { Adapter } from "../classifier.ts";

export const adapter: Adapter = {
	missing: "the classifier is none",
	create: () => null,
};
