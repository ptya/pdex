/** Shared shapes. A validator is an extractor (code) plus a pack (data). */

/** What the caller should do with one item. `unverified` never means "fine". */
export type Outcome = "pass" | "review" | "fail" | "unverified";

export type QuestionSpec =
	| { type: "noul"; instructions: unknown; criteria?: { true?: unknown; false?: unknown } }
	| { type: "choice"; instructions: unknown; criteria: Record<string, unknown> }
	| { type: "score"; instructions: unknown; criteria: unknown[] };

/**
 * How answers become one outcome.
 * `choice` reads one Choice answer through a label map; below the floor the item is handed
 * back rather than acted on — `minConfidenceToPass`, when set, for a choice that maps to pass,
 * else `minConfidence`. `nouls` fails an item on its floors — per question,
 * because the questions are not interchangeable. `mode` says how many have to be missed:
 * `any` (the default) fails the item when one is; `all` only when every one is, for
 * questions that are alternative ways of the item being fine, where a pass is labelled
 * with the floors it met. `failLabel` names a failed item (default "below floor").
 */
export type VerdictRule =
	| { kind: "choice"; question: string; map: Record<string, Outcome>; belowConfidence: Outcome }
	| { kind: "nouls"; failBelow: Record<string, number>; onFail: Outcome; mode?: "any" | "all"; failLabel?: string };

export interface Pack {
	id: string;
	title: string;
	/** An exact version. Behind an alias the model can move, leaving `minConfidence` tuned
	 *  against a version that no longer answers. */
	model: string;
	minConfidence: number;
	/** A lower floor for a choice that maps to `pass`, where a pass is the cheaper error. */
	minConfidenceToPass?: number;
	questions: Record<string, QuestionSpec>;
	verdict: VerdictRule;
}

/** Where a located item sits relative to the change under review. */
export type Scope = "in the diff" | "outside the diff";

/** One thing to judge. `state` is what Jev reads; the rest is for the report. */
export interface Item {
	id: string;
	where: string;
	claim: string;
	state: unknown;
	/** Set when code already settled it — a missing quote needs no model. */
	decided?: { outcome: Outcome; label: string; detail: string };
	/** Set when the item cites a line and a diff was read: whether the change added that line. */
	scope?: Scope;
}

export interface Judged {
	id: string;
	where: string;
	claim: string;
	outcome: Outcome;
	label: string;
	detail: string;
	confidence?: number;
	scope?: Scope;
}

/** A known item whose verdict the pack is calibrated to give. */
export interface Control {
	id: string;
	state: unknown;
	expect: Outcome;
}

/** Distinct code per failure, so a caller can tell them apart without parsing prose. */
export const EXIT = {
	clean: 0,
	findings: 1,
	nothingToCheck: 2,
	inputUnreadable: 3,
	noApiKey: 4,
	apiFailed: 5,
	badPack: 6,
	controlsMissed: 7,
	configStops: 8,
	handedOver: 9,
	badAnswers: 10,
	usage: 64,
} as const;

export class ExitError extends Error {
	// A plain field, not a parameter property: node strips types, and strip-only mode
	// cannot rewrite `constructor(readonly code: number)` into an assignment.
	code: number;
	/** Set when the service answered with a reply that cannot be used, so the failure is no lost connection. */
	answered: boolean;

	constructor(code: number, message: string, opts: { answered?: boolean } = {}) {
		super(message);
		this.code = code;
		this.answered = opts.answered ?? false;
	}
}
