/** Reading the source a document points at. Shared by every extractor that resolves a location. */
import { readFileSync, existsSync, statSync, realpathSync } from "node:fs";
import { basename, isAbsolute, resolve, relative, sep } from "node:path";

export interface Window {
	text: string;
	firstLine: number;
	lastLine: number;
}

/** The `.env.<suffix>` names that are templates, not secrets: the rule of hooks/scripts/block-env-file-read.sh. */
export const ENV_TEMPLATE_SUFFIXES = ["example", "sample", "template", "templates", "dist", "defaults"] as const;

export function isProtectedEnvName(name: string): boolean {
	if (name === ".env" || name === ".envrc") return true;
	return name.startsWith(".env.") && !(ENV_TEMPLATE_SUFFIXES as readonly string[]).includes(name.slice(5));
}

/** Resolve inside `root` only: a file whose real path leaves the project, or an env file, is refused. */
export function resolveInRoot(root: string, file: string): { abs: string } | { refused: string } | null {
	const abs = isAbsolute(file) ? file : resolve(root, file);
	if (!existsSync(abs)) return null;
	let real: string;
	try {
		real = realpathSync(abs);
		const rel = relative(realpathSync(root), real);
		if (rel === ".." || rel.startsWith(`..${sep}`) || isAbsolute(rel)) return { refused: `${file} lies outside the project root` };
	} catch {
		return null;
	}
	if (isProtectedEnvName(basename(abs)) || isProtectedEnvName(basename(real))) return { refused: `${file} is an env file` };
	return statSync(real).isFile() ? { abs } : null;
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
