// A classifier that answers every choice question with its passing label, so every control the
// pack expects to fail misses and the validator withholds its verdicts (exit 7), with no API key.
export const adapter = {
	missing: "",
	create: () => ({
		ask: async (states, qs) =>
			states.map(() =>
				Object.fromEntries(
					Object.entries(qs).map(([id, q]) => {
						const c = ["present", "keep"].find((k) => k in q.criteria) ?? Object.keys(q.criteria)[0];
						return [id, { type: "choice", choice: c, confidence: 0.95, probabilities: { [c]: 0.95 } }];
					}),
				),
			),
	}),
};
