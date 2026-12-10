/** Each disposition a re-specification gives a shipped behavior, with the statements it cites. */
import { readFileSync } from "node:fs";
import { type Item } from "../types.ts";
import { parsePlan } from "./decisions.ts";

export const DISPOSITIONS_HEADING = "Dispositions";
const ROW = /^\s*\|(.+)\|\s*$/;
const SEPARATOR = /^:?-+:?$/;

/** The claim code composes for the model to judge: one fixed sentence per disposition. */
export const CLAIMS: Record<string, string> = {
	"re-affirmed": "The statements keep this behavior exactly as described.",
	changed: "The statements keep this behavior but alter part of it.",
	removed: "The statements say this behavior no longer exists.",
};

export function extractDispositions(docPath: string): Item[] {
	const plan = parsePlan(docPath);
	const lines = readFileSync(docPath, "utf8").split(/\r?\n/);
	const start = lines.findIndex((l) => new RegExp(`^##\\s+${DISPOSITIONS_HEADING}\\s*$`).test(l));
	if (start < 0) return [];

	const items: Item[] = [];
	let header = true;
	for (let i = start + 1; i < lines.length; i++) {
		const line = lines[i]!;
		if (/^##\s/.test(line)) break;
		const m = ROW.exec(line);
		if (!m) continue;
		const cells = m[1]!.split("|").map((c) => c.trim());
		if (cells.length < 3) continue;
		if (header) {
			header = false;
			continue;
		}
		if (cells.every((c) => SEPARATOR.test(c))) continue;

		const [behavior, dispositionRaw, statementsRaw] = cells as [string, string, string];
		const disposition = dispositionRaw.replace(/[*_`]/g, "").trim().toLowerCase();
		const base = { id: `row:${i + 1}`, where: `${docPath}:${i + 1}`, claim: `${disposition}: ${behavior}` };
		if (disposition === "new") continue;
		if (!(disposition in CLAIMS)) {
			items.push({ ...base, state: null, decided: { outcome: "fail", label: "disputed", detail: `"${dispositionRaw}" is not re-affirmed, changed, removed or new` } });
			continue;
		}
		const ids = statementsRaw.split(/[\s,]+/).filter((t) => /^D\d+$/.test(t));
		const missing = ids.filter((id) => !plan.decisions.some((d) => d.id === id));
		if (ids.length === 0) {
			items.push({ ...base, state: null, decided: { outcome: "fail", label: "disputed", detail: "cites no story statement" } });
			continue;
		}
		if (missing.length > 0) {
			items.push({ ...base, state: null, decided: { outcome: "fail", label: "disputed", detail: `cites ${missing.join(", ")}, which the Decision log does not have` } });
			continue;
		}
		items.push({
			...base,
			state: { behavior, statements: ids.map((id) => plan.decisions.find((d) => d.id === id)!.text), claim: CLAIMS[disposition] },
		});
	}
	return items;
}
