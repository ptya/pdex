/** Answers already paid for, keyed by everything that shaped them. */
import { createHash } from "node:crypto";
import { mkdirSync, readFileSync, renameSync, writeFileSync } from "node:fs";
import { homedir } from "node:os";
import { join } from "node:path";
import type { Pack } from "./types.ts";

/** Outside every project: the answers are about text, not about a repo, and must never be committed. */
export function defaultCacheDir(): string {
	return join(process.env.XDG_CACHE_HOME || join(homedir(), ".cache"), "pdex", "validate");
}

/**
 * The model asked, the questions and the state make the answer; the floor and the verdict map do
 * not, so a recalibrated floor re-gates cached answers instead of throwing them away.
 */
export function cacheKey(pack: Pack, state: unknown, model: string): string {
	return createHash("sha256").update(JSON.stringify([model, pack.questions, state])).digest("hex");
}

function pathOf(dir: string, pack: Pack, key: string): string {
	return join(dir, pack.id, key.slice(0, 2), `${key}.json`);
}

/** A cache that cannot be read is a cache miss, never a failed run. */
export function readCached(dir: string, pack: Pack, key: string): Record<string, unknown> | null {
	try {
		const v = JSON.parse(readFileSync(pathOf(dir, pack, key), "utf8"));
		return v && typeof v === "object" ? (v as Record<string, unknown>) : null;
	} catch {
		return null;
	}
}

/** Written whole and renamed into place, so a parallel run never reads half an answer; false when it could not be written. */
export function writeCached(dir: string, pack: Pack, key: string, answers: Record<string, unknown>): boolean {
	const file = pathOf(dir, pack, key);
	try {
		mkdirSync(join(file, ".."), { recursive: true });
		const tmp = `${file}.${process.pid}.tmp`;
		writeFileSync(tmp, JSON.stringify(answers));
		renameSync(tmp, file);
		return true;
	} catch {
		// Losing a cache write costs one request on the next run, nothing more.
		return false;
	}
}
