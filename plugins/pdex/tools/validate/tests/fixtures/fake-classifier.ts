/** A classifier adapter that answers every question the same way, with no key and no network. */
import type { Adapter, Questions } from "../../classifier.ts";

function answer(q: Questions[string]): unknown {
	if (q.type === "choice") {
		const choice = process.env.FAKE_CLASSIFIER_CHOICE ?? Object.keys(q.criteria)[0] ?? "";
		return { type: "choice", choice, confidence: 0.99, probabilities: { [choice]: 0.99 } };
	}
	if (q.type === "noul") return { type: "noul", noul: Number(process.env.FAKE_CLASSIFIER_NOUL ?? "1") };
	return { type: q.type };
}

export const adapter: Adapter = {
	missing: "nothing",
	create: () => ({
		ask: async (states, questions) =>
			states.map(() => Object.fromEntries(Object.entries(questions).map(([id, q]) => [id, answer(q)]))),
	}),
};
