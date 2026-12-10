/** Minimal line diff. Pack files are small, so an O(n·m) LCS is the simplest correct thing. */

export interface AddedRun {
	/** 1-based line number in `next` where the run starts. */
	line: number;
	lines: string[];
}

/** Contiguous runs of lines present in `next` but not in `prev`, in order. */
export function addedRuns(prev: string[], next: string[]): AddedRun[] {
	const n = prev.length;
	const m = next.length;
	// lcs[i][j] = length of the longest common subsequence of prev[i..] and next[j..]
	const lcs: number[][] = Array.from({ length: n + 1 }, () => new Array<number>(m + 1).fill(0));
	for (let i = n - 1; i >= 0; i--)
		for (let j = m - 1; j >= 0; j--)
			lcs[i]![j] = prev[i] === next[j] ? lcs[i + 1]![j + 1]! + 1 : Math.max(lcs[i + 1]![j]!, lcs[i]![j + 1]!);

	const runs: AddedRun[] = [];
	let i = 0;
	let j = 0;
	let open: AddedRun | null = null;
	const close = () => {
		if (open) runs.push(open);
		open = null;
	};
	while (i < n && j < m) {
		if (prev[i] === next[j]) {
			close();
			i++;
			j++;
		} else if (lcs[i + 1]![j]! >= lcs[i]![j + 1]!) {
			// a line only in prev: a deletion, which is never a template gain
			close();
			i++;
		} else {
			open ??= { line: j + 1, lines: [] };
			open.lines.push(next[j]!);
			j++;
		}
	}
	while (j < m) {
		open ??= { line: j + 1, lines: [] };
		open.lines.push(next[j]!);
		j++;
	}
	close();
	return runs;
}

export interface Hunk {
	/** 1-based line in `next` where the hunk sits (where it would sit, for a pure removal). */
	line: number;
	/** 1-based line in `prev` where `before` starts (where it would sit, for a pure addition). */
	prevLine: number;
	before: string[];
	after: string[];
}

/**
 * Each place the two texts differ, both sides together: a reworded line is one hunk with a
 * `before` and an `after`, not a removal and an addition judged apart.
 */
export function hunks(prev: string[], next: string[]): Hunk[] {
	const n = prev.length;
	const m = next.length;
	const lcs: number[][] = Array.from({ length: n + 1 }, () => new Array<number>(m + 1).fill(0));
	for (let i = n - 1; i >= 0; i--)
		for (let j = m - 1; j >= 0; j--)
			lcs[i]![j] = prev[i] === next[j] ? lcs[i + 1]![j + 1]! + 1 : Math.max(lcs[i + 1]![j]!, lcs[i]![j + 1]!);

	const out: Hunk[] = [];
	let open: Hunk | null = null;
	let i = 0;
	let j = 0;
	const close = () => {
		if (open) out.push(open);
		open = null;
	};
	while (i < n || j < m) {
		if (i < n && j < m && prev[i] === next[j]) {
			close();
			i++;
			j++;
			continue;
		}
		open ??= { line: j + 1, prevLine: i + 1, before: [], after: [] };
		if (j >= m || (i < n && lcs[i + 1]![j]! >= lcs[i]![j + 1]!)) open.before.push(prev[i++]!);
		else open.after.push(next[j++]!);
	}
	close();
	return out;
}

/** Whitespace-only and blank-line differences are never a rule the template gained. */
export function isFormattingOnly(lines: string[]): boolean {
	return lines.every((l) => l.trim() === "");
}
