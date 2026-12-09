/** Reading the source a document points at. Shared by every extractor that resolves a location. */
import { readFileSync, existsSync, statSync } from "node:fs";
import { isAbsolute, resolve, relative } from "node:path";

export interface Window {
	text: string;
	firstLine: number;
	lastLine: number;
}

/** Resolve inside `root` only: a citation must never pull a file from outside the project. */
export function resolveInRoot(root: string, file: string): string | null {
	const abs = isAbsolute(file) ? file : resolve(root, file);
	const rel = relative(root, abs);
	if (rel.startsWith("..") || isAbsolute(rel)) return null;
	if (!existsSync(abs) || !statSync(abs).isFile()) return null;
	return abs;
}

/** `before`/`after` pad the cited lines so the model sees the statement in its block. */
export function readWindow(
	abs: string,
	from: number,
	to: number,
	before = 4,
	after = 6,
): Window | null {
	let lines: string[];
	try {
		lines = readFileSync(abs, "utf8").split(/\r?\n/);
	} catch {
		return null;
	}
	if (from < 1 || from > lines.length) return null;
	const first = Math.max(1, from - before);
	const last = Math.min(lines.length, Math.max(to, from) + after);
	const text = lines
		.slice(first - 1, last)
		.map((l, i) => `${first + i}: ${l}`)
		.join("\n");
	return { text, firstLine: first, lastLine: last };
}
