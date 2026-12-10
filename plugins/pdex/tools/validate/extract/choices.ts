/** Each choice an agent settled without asking, from the JSON list the skill wrote to a temp file. */
import { readFileSync } from "node:fs";
import { EXIT, ExitError, type Item } from "../types.ts";

type Entry = string | { choice?: string; where?: string };

export function extractChoices(path: string): Item[] {
	let raw: unknown;
	try {
		raw = JSON.parse(readFileSync(path, "utf8"));
	} catch {
		throw new ExitError(EXIT.inputUnreadable, `cannot read a JSON list of choices at ${path}`);
	}
	if (!Array.isArray(raw)) throw new ExitError(EXIT.inputUnreadable, `${path} must hold a JSON array of choices`);
	return (raw as Entry[]).map((e, i) => {
		const text = (typeof e === "string" ? e : (e?.choice ?? "")).trim();
		if (!text) throw new ExitError(EXIT.inputUnreadable, `${path}: choice ${i + 1} has no text`);
		const where = typeof e === "object" && e !== null && e.where ? e.where : `choice ${i + 1}`;
		// The agent's own reason for the choice stays out: text arguing for its classification
		// is the adversarial state the model reads at face value.
		return { id: `choice:${i + 1}`, where, claim: text, state: { choice: text } };
	});
}
