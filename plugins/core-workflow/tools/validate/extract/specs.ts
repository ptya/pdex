/** Each task/compartment spec in a plan document, as one block. */
import { readFileSync } from "node:fs";
import { EXIT, ExitError, type Item } from "../types.ts";

const HEADING = /^(#{2,4})\s+(.*)$/;
// The field that makes a block a spec rather than prose. Phase 4 names it; a plan scaled
// down still carries it, which is why the heading shape is not what selects blocks.
const SPEC_MARKER = /^\s*\*{0,2}Acceptance criteria\*{0,2}\s*:/im;
const VERIFICATION = /^\s*\*{0,2}Verification\*{0,2}\s*:/im;
// Any line naming acceptance with a colon, in whatever shape: what `nothingToCheck` reports when
// no spec was found, since a plan with criteria in the wrong shape is not a plan without them.
const ACCEPTANCE_ANYWHERE = /\bAcceptance(?:\s+criteria)?\b[^:\n]{0,4}:/i;
// The id `plan` Phase 4 writes a task heading with (`C-3:`, `T12`, `F-002`), and nothing like `Phase 1`.
const TASK_ID = /^\*{0,2}[A-Z]{1,4}-?\d+[a-z]?\b/;

export function extractSpecs(docPath: string): Item[] {
	let doc: string;
	try {
		doc = readFileSync(docPath, "utf8");
	} catch {
		throw new ExitError(EXIT.inputUnreadable, `cannot read the document at ${docPath}`);
	}

	const lines = doc.split(/\r?\n/);
	const starts: { line: number; title: string; depth: number }[] = [];
	lines.forEach((l, i) => {
		const m = HEADING.exec(l);
		if (m) starts.push({ line: i, title: m[2]!.trim(), depth: m[1]!.length });
	});

	// A block ends at the next heading of the same depth or shallower, so a spec keeps its own
	// sub-headings instead of being cut at the first one.
	const blocks = starts.map((here, s) => {
		const next = starts.slice(s + 1).find((h) => h.depth <= here.depth);
		return { ...here, end: next ? next.line : lines.length };
	});
	// A heading whose marker sits only inside child specs is a container, not a spec: deepest
	// blocks are settled first so a parent can subtract them. A heading with no task id inside one
	// that has an id (`#### Verification` under `### C-1: …`) is a part of that task, never a spec.
	// Each spec's own text, without its child specs, keyed by heading line.
	const specs = new Map<number, string>();
	const inTask = (b: (typeof blocks)[number]) =>
		!TASK_ID.test(b.title) && blocks.some((a) => TASK_ID.test(a.title) && a.line < b.line && b.line < a.end);
	for (const b of [...blocks].sort((x, y) => y.depth - x.depth)) {
		if (inTask(b)) continue;
		const own = lines.slice(b.line, b.end).map((l, k) => {
			const at = b.line + k;
			return blocks.some((c) => specs.has(c.line) && c.line > b.line && at >= c.line && at < c.end) ? "" : l;
		}).join("\n");
		if (SPEC_MARKER.test(own)) specs.set(b.line, own);
	}

	const items: Item[] = [];
	for (const b of blocks) {
		const own = specs.get(b.line);
		if (own === undefined) continue;
		const id = `spec:${b.line + 1}`;
		items.push({
			id,
			where: `${docPath}:${b.line + 1}`,
			claim: b.title,
			state: lines.slice(b.line, b.end).join("\n").trim(),
			...(VERIFICATION.test(own)
				? {}
				: {
						decided: {
							outcome: "fail" as const,
							label: "no Verification field",
							detail: `${id}: no Verification field — name the literal command that proves it done`,
						},
					}),
		});
	}
	return items;
}

/**
 * Why a document yielded no spec. Exit 2 alone reads as "this plan carries no criteria", which a
 * plan whose criteria sit in list items or under `Acceptance:` does not mean.
 */
export function whyNoSpecs(docPath: string): string {
	const lines = readFileSync(docPath, "utf8").split(/\r?\n/);
	const near = lines.map((l, i) => ({ l, n: i + 1 })).filter(({ l }) => ACCEPTANCE_ANYWHERE.test(l));
	const shape =
		"A spec is a heading (## to ####, e.g. `### C-1: …`) whose own text has a line that starts `**Acceptance criteria:**`.";
	if (near.length === 0) return `No line in the document names acceptance criteria. ${shape}`;
	const first = near[0]!;
	return [
		`${near.length} ${near.length === 1 ? "line names" : "lines name"} acceptance criteria, but none in that shape — e.g. line ${first.n}: ${first.l.trim().slice(0, 100)}`,
		shape,
	].join("\n");
}
