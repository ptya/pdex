/**
 * The decision log a plan document carries, read once and cut three ways.
 *
 * `plan` writes the interview record, the decision log and the gap candidates in a bullet
 * shape a regex can read, so nothing here needs a Markdown parser. Everything code can
 * settle is settled here: a decision citing no answer, a cite into an answer that is not
 * there, the pair count. Each item carries only the text its question reads.
 */
import { readFileSync } from "node:fs";
import { EXIT, ExitError, type Item } from "../types.ts";

/**
 * The headings the extractor reads, at any depth: `plan`'s Output section writes them by name at
 * `## `, and a stories document may keep its record nested under the story it belongs to.
 */
export const SECTIONS = {
	goal: "Goal",
	nonGoals: "Non-goals",
	interview: "Interview record",
	decisions: "Decision log",
	gaps: "Gap candidates",
} as const;

export interface Answer {
	id: string;
	question: string;
	text: string;
	line: number;
}
export interface Decision {
	id: string;
	from: string[];
	text: string;
	line: number;
}
export interface Candidate {
	id: string;
	text: string;
	line: number;
}
export interface Plan {
	path: string;
	goal: string;
	nonGoals: string[];
	answers: Map<string, Answer>;
	decisions: Decision[];
	candidates: Candidate[];
}

const HEADING = /^(#{1,6})\s+(.*?)\s*$/;
const BULLET = /^\s*[-*+]\s+/;
const ANSWER_Q = /^\s*[-*+]\s+(A\d+)\s+[—–-]+\s+Q:\s*(.*)$/;
const ANSWER_A = /^\s*A:\s*(.*)$/;
const DECISION = /^\s*[-*+]\s+\*{0,2}(D\d+)\*{0,2}\s*(?:\(\s*from\s*([^)]*)\))?\s*:\s*(.*)$/;
const CANDIDATE = /^\s*[-*+]\s+\*{0,2}(G\d+)\*{0,2}\s*:\s*(.*)$/;

type Range = { start: number; end: number; depth: number };

/**
 * Every section under each title, a section running to the next heading of its depth or
 * shallower: a document merged additively may carry a heading twice.
 */
function sectionsOf(lines: string[]): Map<string, Range[]> {
	const out = new Map<string, Range[]>();
	const open: { title: string; depth: number; start: number }[] = [];
	const closeTo = (depth: number, end: number) => {
		while (open.length && open[open.length - 1]!.depth >= depth) {
			const s = open.pop()!;
			out.set(s.title, [...(out.get(s.title) ?? []), { start: s.start, end, depth: s.depth }]);
		}
	};
	lines.forEach((l, i) => {
		const m = HEADING.exec(l);
		if (!m) return;
		const depth = m[1]!.length;
		closeTo(depth, i);
		if (depth >= 2) open.push({ title: m[2]!, depth, start: i + 1 });
	});
	closeTo(1, lines.length);
	return out;
}

/** A bullet runs to the next bullet or blank line; its wrapped lines are kept for the caller to join. */
function bullets(lines: string[], from: number, to: number): { line: number; text: string }[] {
	const out: { line: number; text: string }[] = [];
	for (let i = from; i < to; i++) {
		const l = lines[i]!;
		if (BULLET.test(l)) out.push({ line: i, text: l });
		else if (l.trim() === "") continue;
		else if (out.length > 0 && /^\s/.test(l) && lines[i - 1]!.trim() !== "") out[out.length - 1]!.text += `\n${l}`;
	}
	return out;
}

const oneLine = (s: string) => s.split("\n").map((p) => p.trim()).join(" ").trim();

export function parsePlan(docPath: string): Plan {
	let doc: string;
	try {
		doc = readFileSync(docPath, "utf8");
	} catch {
		throw new ExitError(EXIT.inputUnreadable, `cannot read the document at ${docPath}`);
	}
	// A fenced block is an example: its headings open no section and its bullets are no record.
	// Blanked rather than removed, so every line number still points at the document.
	let fenced = false;
	const lines = doc.split(/\r?\n/).map((l) => {
		if (/^\s*(```|~~~)/.test(l)) {
			fenced = !fenced;
			return "";
		}
		return fenced ? "" : l;
	});
	const sections = sectionsOf(lines);
	const ranges = (title: string): Range[] => sections.get(title) ?? [];
	// The document's Goal and Non-goals are the shallowest ones; a task's own sit deeper.
	const topmost = (title: string): Range[] => {
		const all = ranges(title);
		const depth = Math.min(...all.map((r) => r.depth));
		return all.filter((r) => r.depth === depth);
	};
	const bulletsIn = (title: string) => ranges(title).flatMap((r) => bullets(lines, r.start, r.end));
	// Two bullets under one id would leave one of them unjudged with nothing saying so.
	const seen = new Set<string>();
	const unique = (id: string, section: string) => {
		if (seen.has(id)) throw new ExitError(EXIT.inputUnreadable, `${docPath}: ${id} appears twice in ${section}`);
		seen.add(id);
	};

	const goal = oneLine(topmost(SECTIONS.goal).map((r) => lines.slice(r.start, r.end).join("\n")).join("\n"));
	const nonGoals = topmost(SECTIONS.nonGoals)
		.flatMap((r) => bullets(lines, r.start, r.end))
		.map((b) => oneLine(b.text.replace(BULLET, "")));

	const answers = new Map<string, Answer>();
	for (const b of bulletsIn(SECTIONS.interview)) {
		const parts = b.text.split("\n");
		const q = ANSWER_Q.exec(parts[0]!);
		if (!q) continue;
		unique(q[1]!, SECTIONS.interview);
		const aAt = parts.findIndex((p, i) => i > 0 && ANSWER_A.test(p));
		const question = oneLine(parts.slice(0, aAt < 0 ? parts.length : aAt).join("\n").replace(ANSWER_Q, "$2"));
		const text = aAt < 0 ? "" : oneLine([ANSWER_A.exec(parts[aAt]!)![1]!, ...parts.slice(aAt + 1)].join("\n"));
		answers.set(q[1]!, { id: q[1]!, question, text, line: b.line + 1 });
	}

	const decisions: Decision[] = [];
	for (const b of bulletsIn(SECTIONS.decisions)) {
		const m = DECISION.exec(b.text.split("\n")[0]!);
		if (!m) continue;
		unique(m[1]!, SECTIONS.decisions);
		const from = (m[2] ?? "").split(/[\s,]+/).filter((t) => /^A\d+$/.test(t));
		const text = oneLine([m[3]!, ...b.text.split("\n").slice(1)].join("\n"));
		decisions.push({ id: m[1]!, from, text, line: b.line + 1 });
	}

	const candidates: Candidate[] = [];
	for (const b of bulletsIn(SECTIONS.gaps)) {
		const m = CANDIDATE.exec(b.text.split("\n")[0]!);
		if (!m) continue;
		unique(m[1]!, SECTIONS.gaps);
		candidates.push({ id: m[1]!, text: oneLine([m[2]!, ...b.text.split("\n").slice(1)].join("\n")), line: b.line + 1 });
	}

	return { path: docPath, goal, nonGoals, answers, decisions, candidates };
}

/** One item per decision: its text and the answers it cites, each with the question that drew it. */
export function extractProvenance(docPath: string): Item[] {
	const plan = parsePlan(docPath);
	return plan.decisions.map((d) => {
		const base = { id: d.id, where: `${docPath}:${d.line}`, claim: `${d.id}: ${d.text}` };
		if (d.from.length === 0)
			return { ...base, state: null, decided: { outcome: "fail", label: "unsourced", detail: "cites no owner answer" } };
		const missing = d.from.filter((a) => !plan.answers.has(a));
		if (missing.length > 0)
			return {
				...base,
				state: null,
				decided: { outcome: "fail", label: "unsourced", detail: `cites ${missing.join(", ")}, which the interview record does not have` },
			};
		return {
			...base,
			state: { decision: d.text, owner_answers: d.from.map((a) => ({ question: plan.answers.get(a)!.question, answer: plan.answers.get(a)!.text })) },
		};
	});
}

/** One item per unordered pair of decisions. Never the whole log in one state. */
export function extractConflicts(docPath: string): Item[] {
	const { decisions } = parsePlan(docPath);
	const items: Item[] = [];
	for (let i = 0; i < decisions.length; i++)
		for (let j = i + 1; j < decisions.length; j++) {
			const a = decisions[i]!;
			const b = decisions[j]!;
			items.push({
				id: `${a.id}+${b.id}`,
				where: `${docPath}:${a.line},${b.line}`,
				claim: `${a.id}: ${a.text} / ${b.id}: ${b.text}`,
				state: { a: a.text, b: b.text },
			});
		}
	return items;
}

export const pairCount = (n: number): number => (n * (n - 1)) / 2;

/** One item per gap candidate, against the goal, the non-goals and every decision. */
export function extractGaps(docPath: string): Item[] {
	const plan = parsePlan(docPath);
	if (plan.candidates.length === 0) return [];
	if (!plan.goal)
		throw new ExitError(EXIT.inputUnreadable, `${docPath} has no \`## ${SECTIONS.goal}\` section; gaps needs the goal text`);
	return plan.candidates.map((g) => ({
		id: g.id,
		where: `${docPath}:${g.line}`,
		claim: `${g.id}: ${g.text}`,
		state: {
			candidate: g.text,
			goal: plan.goal,
			non_goals: plan.nonGoals,
			decisions: plan.decisions.map((d) => d.text),
		},
	}));
}
