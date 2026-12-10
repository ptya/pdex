/** Turn a pack's answers into one outcome. All thresholding lives here. */
import { EXIT, ExitError, type Item, type Judged, type Pack } from "./types.ts";

interface ChoiceAnswer {
	type: "choice";
	choice: string;
	confidence: number;
	probabilities: Record<string, number>;
}
interface NoulAnswer {
	type: "noul";
	noul: number;
}

function asChoice(a: unknown, qid: string): ChoiceAnswer {
	const c = a as Partial<ChoiceAnswer>;
	if (!c || c.type !== "choice" || typeof c.choice !== "string" || typeof c.confidence !== "number")
		throw new ExitError(EXIT.badPack, `question "${qid}" did not return a choice answer`);
	return c as ChoiceAnswer;
}

function asNoul(a: unknown, qid: string): NoulAnswer {
	const n = a as Partial<NoulAnswer>;
	if (!n || n.type !== "noul" || typeof n.noul !== "number")
		throw new ExitError(EXIT.badPack, `question "${qid}" did not return a noul answer`);
	return n as NoulAnswer;
}

export function judge(pack: Pack, item: Item, answers: Record<string, unknown> | null): Judged {
	const base = { id: item.id, where: item.where, claim: item.claim, ...(item.scope ? { scope: item.scope } : {}) };
	if (item.decided) return { ...base, ...item.decided };
	if (!answers)
		return { ...base, outcome: "unverified", label: "unverified", detail: "no answer was returned for this item" };

	const rule = pack.verdict;

	if (rule.kind === "choice") {
		const a = asChoice(answers[rule.question], rule.question);
		const mapped = rule.map[a.choice];
		if (!mapped) throw new ExitError(EXIT.badPack, `pack "${pack.id}" has no outcome for choice "${a.choice}"`);
		// Below the floor the model is reporting genuine uncertainty. Hand it back rather
		// than act on it — the caller has context the question did not carry.
		const floor = mapped === "pass" ? (pack.minConfidenceToPass ?? pack.minConfidence) : pack.minConfidence;
		if (a.confidence < floor)
			return {
				...base,
				outcome: rule.belowConfidence,
				label: a.choice,
				confidence: a.confidence,
				detail: `${a.choice} at ${a.confidence.toFixed(2)} confidence, under the ${floor} floor — decide this one yourself`,
			};
		return { ...base, outcome: mapped, label: a.choice, confidence: a.confidence, detail: describe(a) };
	}

	const mode = rule.mode ?? "any";
	if (mode !== "any" && mode !== "all")
		throw new ExitError(EXIT.badPack, `pack "${pack.id}" has an unknown nouls mode "${String(mode)}"`);
	const missed: string[] = [];
	const met: { qid: string; detail: string }[] = [];
	for (const [qid, floor] of Object.entries(rule.failBelow)) {
		const n = asNoul(answers[qid], qid);
		if (n.noul < floor) missed.push(`${qid}=${n.noul.toFixed(2)} (needs ${floor})`);
		else met.push({ qid, detail: `${qid}=${n.noul.toFixed(2)} (needs ${floor})` });
	}
	const failed = mode === "all" ? met.length === 0 : missed.length > 0;
	if (failed) return { ...base, outcome: rule.onFail, label: rule.failLabel ?? "below floor", detail: missed.join(", ") };
	// Under `all` the floors are alternatives, so which one carried the item is the finding.
	if (mode === "all")
		return { ...base, outcome: "pass", label: met.map((m) => m.qid).join(" "), detail: met.map((m) => m.detail).join(", ") };
	return { ...base, outcome: "pass", label: "ok", detail: "every check met its floor" };
}

function describe(a: ChoiceAnswer): string {
	const runnerUp = Object.entries(a.probabilities)
		.filter(([k]) => k !== a.choice)
		.sort((x, y) => y[1] - x[1])[0];
	const tail = runnerUp && runnerUp[1] >= 0.15 ? `, then ${runnerUp[0]} ${runnerUp[1].toFixed(2)}` : "";
	return `${a.choice} ${(a.probabilities[a.choice] ?? 0).toFixed(2)}${tail}`;
}
