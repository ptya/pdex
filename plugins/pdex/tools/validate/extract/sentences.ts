/** Each sentence of a document's prose. Frontmatter, headings, tables, code and word lists stay out. */
import { readFileSync } from "node:fs";
import { EXIT, ExitError, type Item } from "../types.ts";

export const FENCE = /^\s*(```|~~~)/;
export const SKIP = /^\s*(#|\||<!--)/;
export const MARKER = /^\s*(?:[-*+]|\d+\.)\s+|^\s*>\s?/;
const ABBREVIATION = /(?<![eE]\.g\.|[iI]\.e\.|etc\.|vs\.|cf\.)/;
export const BOUNDARY = new RegExp(`${ABBREVIATION.source}(?<=[.!?])\\s+(?=[A-Z"'\`(*_[])`);
const INDENTED_BLOCK = /^(\s{4,}|\t)/;
const QUOTE = /^\s*>\s?(.*)$/;
const LIST_MARKER = /^\s*(?:[-*+]|\d+\.)\s+/;
const MIN_WORDS = 4;

/**
 * A paragraph that is only a comma list of short lowercase items, with no sentence ending, is data.
 * Trailing emphasis, code and quote marks are not the ending: `**Use x, not y, for z.**` is a sentence.
 */
function isWordList(text: string): boolean {
	const items = text.split(",").map((t) => t.trim());
	const end = text.replace(/[*_`"')\]]+$/, "");
	return /^[a-z]/.test(text) && !/[.!?:;]$/.test(end) && items.length >= 3 && items.every((t) => t !== "" && t.split(/\s+/).length <= 4);
}

export function extractSentences(path: string): Item[] {
	let doc: string;
	try {
		doc = readFileSync(path, "utf8");
	} catch {
		throw new ExitError(EXIT.inputUnreadable, `cannot read the document at ${path}`);
	}
	let lines = doc.split(/\r?\n/);
	if (lines[0]?.trim() === "---") {
		const end = lines.findIndex((l, i) => i > 0 && l.trim() === "---");
		if (end > 0) lines = lines.map((l, i) => (i <= end ? "" : l));
	}

	const items: Item[] = [];
	let para: string[] = [];
	let start = 0;
	let inFence = false;
	let isItem = false;
	let inQuote = false;
	// A list item read alone loses the condition its list states; the introducing sentence
	// travels with it, and a paragraph that does not end in a colon introduces nothing.
	let intro: string | null = null;
	const flush = () => {
		if (para.length === 0) return;
		const text = para.join(" ").replace(/\s+/g, " ").trim();
		if (isWordList(text)) {
			if (!isItem) intro = null;
			para = [];
			return;
		}
		const sentences = text.split(BOUNDARY).map((s) => s.trim());
		if (!isItem) intro = text.endsWith(":") ? sentences[sentences.length - 1]! : null;
		for (const t of sentences) {
			if (t.split(/\s+/).length < MIN_WORDS) continue;
			const state = isItem && intro ? { sentence: t, list_intro: intro } : { sentence: t };
			items.push({ id: `s:${start + 1}:${items.length + 1}`, where: `${path}:${start + 1}`, claim: t, state });
		}
		para = [];
	};
	lines.forEach((l, i) => {
		if (FENCE.test(l)) {
			flush();
			inFence = !inFence;
			return;
		}
		if (inFence) return;
		if (l.trim() === "" || SKIP.test(l)) {
			flush();
			if (/^\s*#/.test(l)) intro = null;
			return;
		}
		if (para.length === 0 && INDENTED_BLOCK.test(l)) return;
		// A wrapped blockquote line continues the quote's paragraph, unless it opens a list item.
		const quoteRest = QUOTE.exec(l);
		if (quoteRest && quoteRest[1]!.trim() === "") {
			flush();
			inQuote = true;
			return;
		}
		if (quoteRest && inQuote && para.length > 0 && !LIST_MARKER.test(quoteRest[1]!)) {
			para.push(quoteRest[1]!);
			return;
		}
		inQuote = !!quoteRest;
		const body = quoteRest ? quoteRest[1]! : l;
		if (MARKER.test(l)) flush();
		if (para.length === 0) {
			start = i;
			isItem = MARKER.test(l);
		}
		para.push(body.replace(LIST_MARKER, ""));
	});
	flush();
	return items;
}
