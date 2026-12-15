/** Every run a finalized plan gained or lost since its stamp, against the finalized text in git. */
import { readFileSync } from "node:fs";
import { execFileSync } from "node:child_process";
import { basename, dirname, resolve } from "node:path";
import { EXIT, ExitError, type Item } from "../types.ts";
import { hunks } from "./diff.ts";

const STAMP = /^> Finalized \d[\d-]*, checksum \d+-\d+$/m;
const STAMP_LINE = /^> Finalized /;

function git(dir: string, args: string[]): string | null {
	try {
		return execFileSync("git", ["-C", dir, ...args], { encoding: "utf8", stdio: ["ignore", "pipe", "ignore"] });
	} catch {
		return null;
	}
}

/**
 * The document as the stamp left it: the oldest commit whose copy carries the stamp's checksum.
 * The checksum, not the whole line — a re-stamp of an unchanged document moves only the date.
 */
export function finalizedText(docPath: string, stamp: string): string | null {
	const key = stamp.slice(stamp.indexOf("checksum "));
	const dir = dirname(resolve(docPath));
	const name = basename(docPath);
	const rel = git(dir, ["ls-files", "--full-name", "--", name])?.trim();
	if (!rel) return null;
	const shas = (git(dir, ["log", "--format=%H", "-S", key, "--", name]) ?? "").trim().split("\n").filter(Boolean);
	for (const sha of shas.reverse()) {
		const text = git(dir, ["show", `${sha}:${rel}`]);
		if (text !== null && text.includes(key)) return text;
	}
	return null;
}

const TABLE_ROW = /^\s*\|/;
const TABLE_RULE = /^\s*\|[-:|\s]*$/;
const CHECKBOX = /^(\s*[-*+]\s+)\[[ xX]\](?=\s)/;
const FRONTIER = /^\s*(\*\*)?Frontier(\*\*)?:/i;
const BLOCK_START = /^\s*(#|[-*+]\s|\d+\.\s|>|\|)/;

function cells(row: string): string[] {
	return row.trim().replace(/^\|/, "").replace(/\|$/, "").split(/(?<!\\)\|/);
}

/**
 * Each line with its ledger status reset — a tick to open, a start-now cell to empty, a Frontier
 * paragraph to its label — the slots a tick rewrites on every task. finalize-stamp.sh's
 * ledger_sum is this reset plus extractMaterial's squeeze; material.test.ts holds them to one answer.
 */
export function unledgered(lines: string[]): string[] {
	const out: string[] = [];
	let header = true;
	let startNow = -1;
	let frontier = false;
	for (const line of lines) {
		let l = line.replace(CHECKBOX, "$1[ ]");
		if (TABLE_ROW.test(l)) {
			frontier = false;
			const row = cells(l);
			if (header) startNow = row.findIndex((c) => c.replace(/[*`?]/g, "").trim().toLowerCase() === "start now");
			else if (startNow >= 0 && startNow < row.length && !TABLE_RULE.test(l)) {
				row[startNow] = "";
				l = `|${row.join("|")}|`;
			}
			header = false;
		} else {
			header = true;
			startNow = -1;
			if (FRONTIER.test(l)) {
				l = "Frontier:";
				frontier = true;
			} else if (frontier && l.trim() !== "" && !BLOCK_START.test(l)) l = "";
			else frontier = false;
		}
		out.push(l);
	}
	return out;
}

export function extractMaterial(docPath: string): Item[] {
	let doc: string;
	try {
		doc = readFileSync(docPath, "utf8");
	} catch {
		throw new ExitError(EXIT.inputUnreadable, `cannot read the document at ${docPath}`);
	}
	const stamp = STAMP.exec(doc)?.[0];
	if (!stamp)
		throw new ExitError(EXIT.inputUnreadable, `${docPath} carries no finalize stamp — finalize-stamp.sh --check answers that case`);

	const before = finalizedText(docPath, stamp);
	if (before === null)
		return [
			{
				id: "finalized",
				where: docPath,
				claim: stamp,
				state: null,
				decided: { outcome: "fail", label: "material", detail: "the finalized text is not in git history, so every change since counts as material" },
			},
		];

	const strip = (t: string) => t.split(/\r?\n/).filter((l) => !STAMP_LINE.test(l));
	const squeeze = (lines: string[]) => lines.map((l) => l.replace(/\s+/g, " ").trim()).filter(Boolean).join("\n");
	const [prev, next] = [strip(before), strip(doc)];
	const [prevLedgerless, nextLedgerless] = [unledgered(prev), unledgered(next)];
	const items: Item[] = [];
	for (const h of hunks(prev, next)) {
		const before = h.before.join("\n");
		const after = h.after.join("\n");
		// Whitespace, blank lines and ledger status are cosmetic by construction; no model needed.
		const was = prevLedgerless.slice(h.prevLine - 1, h.prevLine - 1 + h.before.length);
		const is = nextLedgerless.slice(h.line - 1, h.line - 1 + h.after.length);
		if (squeeze(was) === squeeze(is)) continue;
		const kind = h.before.length === 0 ? "added" : h.after.length === 0 ? "removed" : "changed";
		const shown = (kind === "removed" ? h.before : h.after).find((l) => l.trim() !== "")?.trim().slice(0, 90) ?? "";
		items.push({ id: `${kind}:${h.line}`, where: `${docPath}:${h.line}`, claim: `${kind}: ${shown}`, state: { before, after } });
	}
	return items;
}
