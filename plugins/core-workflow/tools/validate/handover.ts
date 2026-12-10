/** Questions handed to an agent in a file, and its answers file read back through the classifier port. */
import { createHash } from "node:crypto";
import { mkdirSync, readFileSync, rmSync, writeFileSync } from "node:fs";
import { dirname, join } from "node:path";
import { tmpdir } from "node:os";
import { EXIT, ExitError } from "./types.ts";
import type { Classifier, Questions } from "./classifier.ts";

/**
 * The classifier probability each certainty word stands for. The floors were tuned on those
 * probabilities: certain and probable clear every floor up to 0.65, and uncertain sits under 0.5,
 * so an unsure agent is handed back or flagged where an unsure classifier would be.
 */
export const CERTAINTY = { certain: 0.99, probable: 0.7, uncertain: 0.45 } as const;
type Certainty = keyof typeof CERTAINTY;

const MEANS: Record<Certainty, string> = {
	certain: "the state settles the answer; no careful reader would answer otherwise",
	probable: "the answer is the better reading, but the state leaves room for another",
	uncertain: "the state does not settle the answer; it needs context the state does not carry",
};

const INSTRUCTIONS = [
	"Answer every question in `questions` for every entry of `items`, judging each item on its `state` alone; the questions name the state's fields in backticks.",
	"A choice question's answer is one key of its `criteria`, whose text defines it. A noul question's answer is true when its statement holds of the state, false when it does not.",
	"Rate each answer certain, probable or uncertain, as `answers_file.certainty` defines them.",
	"Write one JSON object shaped as `answers_file.shape`: under `answers`, every item's id, each holding one answer per question id. Leave no item out, add no id that is not in `items`, and add no other key.",
].join(" ");

/** Bound to the questions as well as the state, so an answers file written for other questions matches no item. */
export function itemId(questions: Questions, state: unknown): string {
	return createHash("sha256").update(JSON.stringify([questions, state])).digest("hex").slice(0, 12);
}

const ONE_OF_CERTAINTY = `one of: ${Object.keys(CERTAINTY).join(" | ")}`;

function answerShape(qid: string, q: Questions[string]): Record<string, string> {
	if (q.type === "choice") return { choice: `one of: ${Object.keys(q.criteria).join(" | ")}`, certainty: ONE_OF_CERTAINTY };
	if (q.type === "noul") return { value: "true or false", certainty: ONE_OF_CERTAINTY };
	throw new ExitError(EXIT.badPack, `question "${qid}" is a ${q.type} question, which an answers file cannot carry`);
}

/** Sorted by id, so the order says nothing about which items are controls. */
export function handOverDocument(questions: Questions, states: readonly unknown[]) {
	const byId = new Map(states.map((s) => [itemId(questions, s), s] as const));
	return {
		instructions: INSTRUCTIONS,
		questions,
		items: [...byId.keys()].sort().map((id) => ({ id, state: byId.get(id) })),
		answers_file: {
			shape: { answers: { "<item id>": Object.fromEntries(Object.entries(questions).map(([qid, q]) => [qid, answerShape(qid, q)])) } },
			certainty: MEANS,
		},
	};
}

/**
 * Where a run's hand-over goes: under the temp folder, named from the validator and what picks its
 * items, so the same run names the same file. The answers file is that path with `.answers.json`.
 */
export function handOverPaths(validator: string, input: readonly (string | null)[]): { file: string; answers: string } {
	const base = join(tmpdir(), "core-workflow-handover", `${validator}-${createHash("sha256").update(JSON.stringify([validator, ...input])).digest("hex").slice(0, 12)}`);
	return { file: `${base}.json`, answers: `${base}.answers.json` };
}

/**
 * Writes the questions it is asked to the hand-over file and stops the run with exit 9. An answers
 * file at the path it names is removed first, so the agent that answers writes a new file.
 */
export function handOverClassifier(paths: { file: string; answers: string }): Classifier {
	return {
		async ask(states, questions) {
			const doc = handOverDocument(questions, states);
			try {
				rmSync(paths.answers, { force: true });
			} catch (e) {
				throw new ExitError(EXIT.inputUnreadable, `cannot remove the answers file ${paths.answers}: ${(e as Error).message}`);
			}
			try {
				mkdirSync(dirname(paths.file), { recursive: true });
				writeFileSync(paths.file, `${JSON.stringify(doc, null, 2)}\n`);
			} catch (e) {
				throw new ExitError(EXIT.inputUnreadable, `cannot write the hand-over ${paths.file}: ${(e as Error).message}`);
			}
			throw new ExitError(
				EXIT.handedOver,
				`HANDED OVER: ${doc.items.length} items for an agent to answer are in ${paths.file}; write the answers to ${paths.answers} and run the same command again with --answers ${paths.answers}`,
			);
		},
	};
}

const isObject = (v: unknown): v is Record<string, unknown> => typeof v === "object" && v !== null && !Array.isArray(v);
const sameKeys = (o: Record<string, unknown>, keys: string[]) => Object.keys(o).sort().join("\n") === [...keys].sort().join("\n");

/** Answers from an agent's answers file, in the gate's shape; any gap or misshape stops the run with exit 10. */
export function answersClassifier(file: string): Classifier {
	const bad = (why: string) => new ExitError(EXIT.badAnswers, `answers file ${file}: ${why}`);
	let text: string;
	try {
		text = readFileSync(file, "utf8");
	} catch (e) {
		throw bad(`cannot be read: ${(e as Error).message}`);
	}
	let data: unknown;
	try {
		data = JSON.parse(text);
	} catch (e) {
		throw bad(`is not JSON: ${(e as Error).message}`);
	}
	const answers = isObject(data) ? data.answers : undefined;
	if (!isObject(data) || !sameKeys(data, ["answers"]) || !isObject(answers)) throw bad(`holds no "answers" object as its only key`);

	return {
		async ask(states, questions) {
			const ids = states.map((s) => itemId(questions, s));
			const asked = new Set(ids);
			const lacking = [...asked].filter((id) => !Object.hasOwn(answers, id));
			if (lacking.length > 0) throw bad(`lacks item ${lacking.join(", ")}`);
			const unknown = Object.keys(answers).filter((id) => !asked.has(id));
			if (unknown.length > 0) throw bad(`holds item ${unknown.join(", ")}, which this run did not ask; hand the questions over again`);
			return ids.map((id) => toGate(id, answers[id], questions, bad));
		},
	};
}

function toGate(id: string, entry: unknown, questions: Questions, bad: (why: string) => ExitError): Record<string, unknown> {
	const qids = Object.keys(questions);
	if (!isObject(entry) || !sameKeys(entry, qids)) throw bad(`item ${id}: needs exactly one answer per question: ${qids.join(", ")}`);
	return Object.fromEntries(
		qids.map((qid) => {
			const q = questions[qid]!;
			const a = entry[qid];
			const at = `item ${id}: question ${qid}`;
			const keys = q.type === "choice" ? ["choice", "certainty"] : ["value", "certainty"];
			if (q.type !== "choice" && q.type !== "noul") throw bad(`${at}: a ${q.type} question cannot be answered from a file`);
			if (!isObject(a) || !sameKeys(a, keys)) throw bad(`${at}: needs exactly the keys ${keys.join(", ")}`);
			if (!Object.hasOwn(CERTAINTY, a.certainty as string))
				throw bad(`${at}: certainty ${JSON.stringify(a.certainty)} is not one of ${Object.keys(CERTAINTY).join(", ")}`);
			const p = CERTAINTY[a.certainty as Certainty];
			if (q.type === "noul") {
				if (typeof a.value !== "boolean") throw bad(`${at}: value ${JSON.stringify(a.value)} is not true or false`);
				// An uncertain answer misses a 0.5 floor whichever way it leans.
				return [qid, { type: "noul", noul: a.certainty === "uncertain" ? p : a.value ? p : 1 - p }];
			}
			const choices = Object.keys(q.criteria);
			if (typeof a.choice !== "string" || !choices.includes(a.choice))
				throw bad(`${at}: choice ${JSON.stringify(a.choice)} is not one of ${choices.join(", ")}`);
			return [qid, { type: "choice", choice: a.choice, confidence: p, probabilities: { [a.choice]: p } }];
		}),
	);
}
