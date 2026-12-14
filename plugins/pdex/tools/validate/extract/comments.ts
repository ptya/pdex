/** Comments a change ADDED, paired with the code they sit above. */
import { spawnSync } from "node:child_process";
import { readFileSync } from "node:fs";
import { resolve } from "node:path";
import { EXIT, ExitError, type Item } from "../types.ts";

type Family = "c" | "hash";

/** Markdown is absent on purpose: this judges code comments; prose is the review side's job. */
function familyOf(file: string): Family | null {
	// Vendored and generated trees are not authored content, and this repo commits its one
	// dependency — an npm update would otherwise arrive as hundreds of comments to review.
	if (/(^|\/)(node_modules|dist|build|vendor)\//.test(file)) return null;
	if (/\.min\.[cm]?jsx?$/.test(file)) return null;
	if (/\.(ts|tsx|js|jsx|mjs|cjs)$/.test(file)) return "c";
	if (/\.(sh|ya?ml|py)$/.test(file)) return "hash";
	return null;
}

function isComment(line: string, family: Family): boolean {
	const t = line.trim();
	if (t === "") return false;
	if (family === "hash") return t.startsWith("#") && !t.startsWith("#!");
	return t.startsWith("//") || t.startsWith("/*") || t.startsWith("{/*") || /^\*(?:[\s/]|$)/.test(t);
}

/** Machine noise is not prose and must not be judged as prose. */
function isNoise(line: string, family: Family): boolean {
	const t = line.trim();
	if (/^(#!|-{6,}|={6,})/.test(t)) return true;
	const body = family === "hash" ? t.replace(/^#+/, "") : t.replace(/^(\{?\/\*+|\/\/+|\*+)/, "").replace(/\*+\/\}?$/, "");
	if (!/[A-Za-z0-9]/.test(body)) return true;
	return /^\s*(eslint-|@ts-|prettier-ignore|stylelint-|shellcheck |noqa|type: ignore|pragma:|fmt:|pylint:|mypy:|istanbul ignore|c8 ignore|v8 ignore|<reference|webpack|@vite-ignore)/.test(body);
}

interface Line {
	kind: "add" | "ctx";
	text: string;
	n: number;
	/** A heredoc body line: data fed to a command, so a `#` in it is never a comment. */
	data?: boolean;
}

/** The delimiter a line opens a heredoc with, outside quotes; `<<<` is a herestring, not one. */
function heredocOpener(line: string): string | null {
	const m = /(^|[^<])<<-?[ \t]*(['"]?)([A-Za-z_][A-Za-z0-9_]*)\2/.exec(line);
	if (!m) return null;
	const before = line.slice(0, m.index + m[1]!.length);
	const odd = (q: string) => (before.split(q).length - 1) % 2 === 1;
	return odd("'") || odd('"') ? null : m[3]!;
}

export function readDiff(root: string, diffFile?: string, range?: string): string {
	if (diffFile) {
		try {
			return readFileSync(diffFile, "utf8");
		} catch {
			throw new ExitError(EXIT.inputUnreadable, `cannot read the diff at ${diffFile}`);
		}
	}
	const git = (args: string[]): string => {
		const r = spawnSync("git", args, { cwd: root, encoding: "utf8", maxBuffer: 64 * 1024 * 1024 });
		if (r.error) throw new ExitError(EXIT.inputUnreadable, `git failed in ${root}: ${r.error.message}`);
		// `diff --no-index` exits 1 when the files differ, which is the normal case here.
		if (r.status !== 0 && r.status !== 1)
			throw new ExitError(EXIT.inputUnreadable, `git ${args[0]} failed in ${root}: ${(r.stderr || "").trim()}`);
		return r.stdout ?? "";
	};

	// A committed range has no untracked files to add.
	if (range) return git(["diff", range.includes("...") ? range : range.replace("..", "..."), "--unified=8"]);

	// Staged and unstaged together, matching what `review` scopes itself to, then the
	// untracked files `git diff HEAD` cannot see. A new file is all added lines, so skipping
	// it would exempt exactly the comments most likely to be wrong.
	const parts = [git(["diff", "HEAD", "--unified=8"])];
	for (const f of git(["ls-files", "--others", "--exclude-standard"]).split("\n").filter(Boolean))
		parts.push(git(["diff", "--no-index", "--unified=8", "/dev/null", f]));
	return parts.join("\n");
}

/**
 * The lines the change added, by file, in new-file numbering. Paths are read as the diff
 * prints them, relative to `base`; a new file is every line of it.
 */
export function addedLines(diff: string, base: string): Map<string, Set<number>> {
	const added = new Map<string, Set<number>>();
	let lines: Set<number> | null = null;
	let n = 0;
	for (const raw of diff.split(/\r?\n/)) {
		if (raw.startsWith("+++ ")) {
			const p = raw.slice(4).trim();
			if (p === "/dev/null") {
				lines = null;
				continue;
			}
			const file = resolve(base, p.replace(/^b\//, ""));
			lines = added.get(file) ?? new Set<number>();
			added.set(file, lines);
			continue;
		}
		if (raw.startsWith("@@")) {
			const m = /^@@ -\d+(?:,\d+)? \+(\d+)/.exec(raw);
			n = m ? Number(m[1]) : 1;
			continue;
		}
		if (!lines || raw.startsWith("---") || raw.startsWith("-") || raw.startsWith("\\")) continue;
		if (raw.startsWith("+")) lines.add(n);
		if (raw.startsWith("+") || raw.startsWith(" ")) n++;
	}
	return added;
}

/** The checkout's top directory, which diff paths are relative to; `root` itself when it is not a checkout. */
export function diffBase(root: string): string {
	const r = spawnSync("git", ["rev-parse", "--show-toplevel"], { cwd: root, encoding: "utf8" });
	const top = r.status === 0 ? (r.stdout ?? "").trim() : "";
	return top ? resolve(top) : resolve(root);
}

export function extractComments(diff: string): Item[] {
	const items: Item[] = [];
	let file = "";
	let family: Family | null = null;
	let buf: Line[] = [];
	let n = 0;
	// A heredoc opened in the hunk runs to its delimiter line. One opened above the hunk cannot be
	// seen, so its body still reads as code — the gap is false comments, never hidden ones.
	let delim: string | null = null;

	const flush = () => {
		if (!family || buf.length === 0) return;
		let i = 0;
		while (i < buf.length) {
			if (!(buf[i]!.kind === "add" && !buf[i]!.data && isComment(buf[i]!.text, family))) {
				i++;
				continue;
			}
			const start = i;
			while (i < buf.length && buf[i]!.kind === "add" && !buf[i]!.data && isComment(buf[i]!.text, family)) i++;
			const block = buf.slice(start, i);
			// A block of pure pragmas or dividers carries no prose to judge.
			if (block.every((l) => isNoise(l.text, family!))) continue;
			const code = buf
				.slice(i)
				.filter((l) => (l.data || !isComment(l.text, family!)) && l.text.trim() !== "")
				.slice(0, 8)
				.map((l) => l.text)
				.join("\n");
			items.push({
				id: `${file}:${block[0]!.n}`,
				where: `${file}:${block[0]!.n}`,
				claim: block[0]!.text.trim().slice(0, 90),
				state: {
					language: file.split(".").pop() ?? "",
					comment: block.map((l) => l.text).join("\n"),
					code: code || "(no code follows this comment in the diff)",
				},
			});
		}
		buf = [];
	};

	for (const raw of diff.split(/\r?\n/)) {
		if (raw.startsWith("+++ ")) {
			flush();
			delim = null;
			const p = raw.slice(4).trim();
			file = p === "/dev/null" ? "" : p.replace(/^b\//, "");
			family = file ? familyOf(file) : null;
			continue;
		}
		if (raw.startsWith("@@")) {
			flush();
			delim = null;
			const m = /^@@ -\d+(?:,\d+)? \+(\d+)/.exec(raw);
			n = m ? Number(m[1]) : 1;
			continue;
		}
		if (!family) continue;
		if (!raw.startsWith("+") && !raw.startsWith(" ")) continue;
		const text = raw.slice(1);
		const data = family === "hash" && delim !== null;
		if (data && text.replace(/^\t+/, "") === delim) delim = null;
		else if (family === "hash" && !data) delim = heredocOpener(text);
		buf.push({ kind: raw.startsWith("+") ? "add" : "ctx", text, n: n++, data });
		// A removed line advances neither the new-file counter nor the block.
	}
	flush();
	return items;
}
