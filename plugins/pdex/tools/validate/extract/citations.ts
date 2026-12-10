/** Every `file:line` a document cites, paired with the source at that location. */
import { readFileSync } from "node:fs";
import { EXIT, ExitError, type Item } from "../types.ts";
import { readWindow, resolveInRoot } from "./source.ts";
import { BOUNDARY, FENCE, MARKER, SKIP } from "./sentences.ts";

// A path then :line, optionally :line-line, then more lines after commas (`:6,15`). Requires a
// dot in the final segment so prose like "step 2:3" and a bare "TODO:42" are not read as
// citations. Route-style segments — `(app)`, `[id]`, `+page` — and a leading dot (`.claude/`)
// are part of the path.
const CITATION =
	/(?<![\w./()+[\]@~-])((?:[\w.()+[\]@~-]*\/)*[\w.()+[\]@~-]*[\w)\]-]\.[A-Za-z]\w*):(\d+)(?:-(\d+))?((?:,\d+(?:-\d+)?)*)\b/g;

/** A backtick run, then everything up to the next run of the same length. */
const CODE_SPAN = /(?<!`)(`+)(.+?)\1(?!`)/g;
/** A `*` emphasis pair around a word. A lone `*` — `a * b`, `**kwargs` — is not decoration. */
const EMPHASIS = /(?<![\w*])(\*{1,3})(?=\S)(.+?)(?<=\S)\1(?![\w*])/g;

/**
 * Markdown decoration carries no meaning for the judgment; the sentence does. The judge reads the
 * claim beside the untouched source, so a code span keeps its contents and `_` is never stripped:
 * a stray `_italic_` costs nothing, an `APP_VERSION` read as `APPVERSION` is a false contradiction.
 */
function claimOf(text: string): string {
	const prose = (s: string) => s.replace(EMPHASIS, "$2");
	const line = text.replace(/^\s*(?:[-*+]|\d+\.)\s+/, "").replace(/^#+\s*/, "");
	let out = "";
	let last = 0;
	for (const m of line.matchAll(CODE_SPAN)) {
		out += prose(line.slice(last, m.index)) + m[2];
		last = m.index! + m[0].length;
	}
	return (out + prose(line.slice(last))).trim();
}

/**
 * Drop a markdown link's text, and everything up to the last bracket the path does not close:
 * `(app)` is a route segment, `loader(` and `fn([` are the prose around a path.
 */
function pathOf(raw: string): string {
	const p = raw.includes("](") ? raw.slice(raw.lastIndexOf("](") + 2) : raw;
	const open: number[] = [];
	for (let i = 0; i < p.length; i++) {
		const c = p[i]!;
		if (c === "(" || c === "[") open.push(i);
		else if ((c === ")" || c === "]") && open.length) open.pop();
	}
	return open.length ? p.slice(open[open.length - 1]! + 1) : p;
}

/** A `Key:` or `**Key:**` line starts its own claim, as a list marker does. */
const LABEL = /^\s*(?:\*\*[^*]{1,40}\*\*\s*:?|[A-Z][\w /()-]{0,40}:)(?:\s|$)/;
/** Two trailing spaces or a backslash end a line on purpose; the next line is not the same claim. */
const HARD_BREAK = /(?: {2,}|\\)$/;

interface Piece {
	idx: number;
	text: string;
	at: number;
}

/**
 * The document as blocks a sentence can span: a paragraph or a list item joins its wrapped
 * lines. A heading, a table row, a comment and a line inside a code fence stand alone, and a
 * labelled line or a hard break ends the block the way a list marker does.
 */
function blocksOf(lines: string[]): Piece[][] {
	const blocks: Piece[][] = [];
	let cur: Piece[] = [];
	let len = 0;
	let inFence = false;
	const flush = () => {
		if (cur.length) blocks.push(cur);
		cur = [];
		len = 0;
	};
	const add = (idx: number, line: string) => {
		const text = line.trim();
		if (cur.length) len += 1;
		cur.push({ idx, text, at: len });
		len += text.length;
	};
	lines.forEach((l, i) => {
		if (FENCE.test(l)) {
			flush();
			inFence = !inFence;
			return;
		}
		if (inFence || SKIP.test(l)) {
			flush();
			add(i, l);
			flush();
			return;
		}
		if (l.trim() === "") return flush();
		if (MARKER.test(l) || LABEL.test(l)) flush();
		add(i, l);
		if (HARD_BREAK.test(l)) flush();
	});
	flush();
	return blocks;
}

/** Words that point at a source without saying anything about it. */
const POINTER = /^(?:see|also|cf|source|sources|per|at|in|and)$/i;

/** True when `sentence` says nothing once its citations and pointer words are gone. */
function onlyPoints(sentence: string): boolean {
	return !sentence
		.replace(CITATION, " ")
		.split(/[^\p{L}\p{N}]+/u)
		.some((w) => w !== "" && !POINTER.test(w));
}

/**
 * The span of the sentence of `text` that holds offset `at`. A citation standing as its own
 * sentence ("See src/x.ts:2.") cites the sentence before it, which joins the span — alone it
 * carries nothing a contradiction could be read from.
 */
function sentenceAt(text: string, at: number): { start: number; end: number } {
	const starts = [0];
	let end = text.length;
	for (const m of text.matchAll(new RegExp(BOUNDARY.source, "g"))) {
		if (m.index! + m[0].length <= at) starts.push(m.index! + m[0].length);
		else if (m.index! >= at) {
			end = m.index!;
			break;
		}
	}
	const own = starts[starts.length - 1]!;
	if (starts.length < 2 || !onlyPoints(text.slice(own, end))) return { start: own, end };
	return { start: starts[starts.length - 2]!, end };
}

/** The `**Scope:** In:` run a plan line opens with, list marker included; each clause cut from the line keeps it. */
const LABEL_RUN = /^(?:(?:[-*+]|\d+\.)\s+)?(?:(?:\*\*[^*]{1,40}:\*\*|\*\*[^*]{1,40}\*\*\s*:|[A-Z][\w /()-]{0,40}:)\s+)+/;

/**
 * The clause of the sentence at `at` that holds it: a line citing several locations states one
 * fact per clause, and the judge sees one location's code. A comma cuts only when the sentence
 * cites two or more locations; otherwise it is ordinary punctuation. A clause that only points
 * takes the clause before it, as a sentence does.
 */
function clauseAt(text: string, at: number): string {
	const { start, end } = sentenceAt(text, at);
	const sentence = text.slice(start, end);
	const code = [...sentence.matchAll(CODE_SPAN)].map((m) => [m.index!, m.index! + m[0].length] as const);
	const cited = new Set([...sentence.matchAll(CITATION)].map((m) => pathOf(m[1]!) + m[0].slice(m[1]!.length)));
	const starts = [0];
	const ends: number[] = [];
	for (const m of sentence.matchAll(cited.size > 1 ? /[;,]\s+/g : /;\s+/g)) {
		if (code.some(([a, b]) => m.index! > a && m.index! < b)) continue;
		ends.push(m.index!);
		starts.push(m.index! + m[0].length);
	}
	ends.push(sentence.length);
	let i = 0;
	while (i + 1 < starts.length && starts[i + 1]! <= at - start) i++;
	const from = i > 0 && onlyPoints(sentence.slice(starts[i], ends[i])) ? starts[i - 1]! : starts[i]!;
	const clause = sentence.slice(from, ends[i]);
	const label = from > 0 ? LABEL_RUN.exec(sentence)?.[0] : undefined;
	return label ? `${label.trimEnd()} ${clause}` : clause;
}

export function extractCitations(docPath: string, root: string): Item[] {
	let doc: string;
	try {
		doc = readFileSync(docPath, "utf8");
	} catch {
		throw new ExitError(EXIT.inputUnreadable, `cannot read the document at ${docPath}`);
	}

	const items: Item[] = [];
	const seen = new Set<string>();
	for (const block of blocksOf(doc.split(/\r?\n/))) {
		const joined = block.map((p) => p.text).join(" ");
		for (const piece of block) {
			for (const m of piece.text.matchAll(CITATION)) {
				const [, raw, fromRaw, toRaw, more] = m;
				const file = pathOf(raw!);
				// A table row's cells read together; a sentence cut out of one cell loses its column.
				const claim = claimOf(SKIP.test(piece.text) ? piece.text : clauseAt(joined, piece.at + m.index!));
				const spans = [`${fromRaw}${toRaw ? `-${toRaw}` : ""}`, ...(more ? more.slice(1).split(",") : [])];
				for (const span of spans) {
					const [from, to = from] = span.split("-").map(Number) as [number, number?];
					const where = `${file}:${span}`;
					const key = `${where}@${piece.idx}`;
					if (seen.has(key)) continue;
					seen.add(key);
					const base = { id: key, where, claim };

					// A citation into a file that is not there needs no model, and neither does one
					// past the end of the file. Both are settled by reading the tree.
					const at = resolveInRoot(root, file);
					if (!at || "refused" in at) {
						items.push({
							...base,
							state: null,
							decided: at
								? { outcome: "fail", label: "unreadable", detail: at.refused }
								: { outcome: "fail", label: "no such file", detail: `${file} does not exist under the project root` },
						});
						continue;
					}
					const win = readWindow(at.abs, from, to);
					if (!win) {
						items.push({
							...base,
							state: null,
							decided: { outcome: "fail", label: "no such line", detail: `${file} has no line ${from}` },
						});
						continue;
					}
					items.push({
						...base,
						state: { claim, cited_location: where, code: win.text },
					});
				}
			}
		}
	}
	return items;
}
