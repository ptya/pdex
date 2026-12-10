/** Review findings, each paired with the source it accuses. */
import { readFileSync } from "node:fs";
import { EXIT, ExitError, type Item } from "../types.ts";
import { readWindow, resolveInRoot } from "./source.ts";

export interface RawFinding {
	headline?: string;
	what?: string;
	why?: string;
	severity?: string;
	reviewer?: string;
	file?: string;
	line?: number;
}

const LOCATION = /\b([\w./-]*[\w-]+\.[A-Za-z][\w]*):(\d+)\b/;
const LOCATIONS = new RegExp(LOCATION.source, "g");
/** Locations past the first that travel with a finding. */
const MORE_LOCATIONS = 2;

/** `added` is the change's added lines by absolute path. Outside the diff says only that the change
 *  did not write the cited line: a caller the change broke sits outside it too. */
export function extractFindings(jsonPath: string, root: string, added?: Map<string, Set<number>>): Item[] {
	let raw: unknown;
	try {
		raw = JSON.parse(readFileSync(jsonPath, "utf8"));
	} catch (e) {
		throw new ExitError(EXIT.inputUnreadable, `cannot read findings JSON at ${jsonPath}: ${(e as Error).message}`);
	}
	const list = Array.isArray(raw) ? raw : (raw as { findings?: unknown[] })?.findings;
	if (!Array.isArray(list)) throw new ExitError(EXIT.inputUnreadable, `${jsonPath} is not an array of findings`);

	return (list as RawFinding[]).map((f, i) => {
		const headline = (f.headline ?? "").trim();
		const what = (f.what ?? "").trim();
		const why = (f.why ?? "").trim();
		// The format puts the location inside What; an explicit field wins when present.
		const m = what.match(LOCATION);
		const file = f.file ?? m?.[1];
		const line = f.line ?? (m ? Number(m[2]) : undefined);
		const tag = f.reviewer ? ` (${f.reviewer})` : "";
		const base = {
			id: `finding:${i}`,
			where: file && line ? `${file}:${line}` : "no location",
			claim: headline || what || `finding ${i}`,
		};

		if (!file || !line)
			return {
				...base,
				state: null,
				decided: {
					outcome: "review" as const,
					label: "no location",
					detail: `finding ${i}${tag} names no file:line, so nothing can be checked against it`,
				},
			};
		const at = resolveInRoot(root, file);
		if (!at || "refused" in at)
			return {
				...base,
				state: null,
				decided: at
					? { outcome: "fail" as const, label: "unreadable", detail: at.refused }
					: { outcome: "fail" as const, label: "no such file", detail: `${file} does not exist under the project root` },
			};
		const abs = at.abs;
		const win = readWindow(abs, line, line, 6, 10);
		if (!win)
			return {
				...base,
				state: null,
				decided: { outcome: "fail" as const, label: "no such line", detail: `${file} has no line ${line}` },
			};
		// A defect between two files — a selector overriding another file's rule, a caller passing
		// what the callee does not expect — cannot be seen in one window, so every location named
		// in What travels, each under its path. A one-location finding keeps the bare window.
		const others = [...what.matchAll(LOCATIONS)]
			.map((o) => ({ file: o[1]!, line: Number(o[2]) }))
			.filter((o, k, all) => !(o.file === file && o.line === line) && all.findIndex((x) => x.file === o.file && x.line === o.line) === k)
			.slice(0, MORE_LOCATIONS)
			.flatMap((o) => {
				const at = resolveInRoot(root, o.file);
				const w = at && "abs" in at ? readWindow(at.abs, o.line, o.line, 6, 10) : null;
				return w ? [`// ${o.file}\n${w.text}`] : [];
			});
		const code = others.length ? [`// ${file}\n${win.text}`, ...others].join("\n\n") : win.text;
		const defect = `${headline} ${what}`.trim();
		const scope = added ? { scope: added.get(abs)?.has(line) ? ("in the diff" as const) : ("outside the diff" as const) } : {};
		return { ...base, ...scope, state: why ? { defect, consequence: why, code } : { defect, code } };
	});
}
