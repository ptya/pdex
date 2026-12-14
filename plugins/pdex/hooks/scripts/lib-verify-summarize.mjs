// The pure half of verify-summarize: classification, failure detection and the summaries,
// with no I/O. Imported by the PostToolUse worker (verify-summarize.mjs, under Node) and by the
// function-hook mod (hooks/mods/verify-summarize.ts, in Claude Code's module environment), so it
// may use no Node API and no global beyond the language's own.

// ─── Tunable constants ──────────────────────────────────────────────────────
// Hard cap on lines kept per kind when a command FAILS. Success collapses to ~1
// line per workspace regardless.
const MAX_FAIL_LINES = {
	test: 40,
	typecheck: 40,
	lint: 40,
	build: 30,
	check: 48,
	format: 24,
	default: 40,
};

// ─── output extraction ──────────────────────────────────────────────────────
export function extractOutput(resp) {
	if (resp == null) return null;
	if (typeof resp === 'string') return { text: resp, shape: 'string', exit: undefined, raw: resp };
	if (typeof resp === 'object') {
		const parts = [];
		if (typeof resp.stdout === 'string') parts.push(resp.stdout);
		if (typeof resp.stderr === 'string' && resp.stderr) parts.push(resp.stderr);
		let text = parts.join('\n');
		if (!text && typeof resp.output === 'string') text = resp.output;
		if (!text && typeof resp.content === 'string') text = resp.content;
		const exit =
			typeof resp.exit_code === 'number'
				? resp.exit_code
				: typeof resp.exitCode === 'number'
					? resp.exitCode
					: undefined;
		return { text, shape: 'object', exit, raw: resp };
	}
	return null;
}

// ─── command classification ───────────────────────────────────────────────
// A command is read for what it RUNS, as block-truncated-verify.sh builds its kw_cmd view: heredoc
// bodies, quoted regions, comments and redirect targets are data, so `node -e "… a.test.ts …"`
// runs node, not a test. Returns one word list per command, split at unquoted `&&`, `||`, `;`,
// `|`, `&`, newlines, parentheses and backticks.
// With { quoted: true }, as lead-gate.mjs reads a command, a quoted region is text of its word, quotes
// removed, and an unquoted `$( … )` or backtick span is text of its word, unsplit and unparsed.
export function commandSegments(command, { quoted = false } = {}) {
	const segments = [[]];
	const pending = []; // heredoc delimiters whose bodies start at the next newline
	const n = command.length;
	let word = '';
	let i = 0;
	const flush = () => {
		if (word) segments[segments.length - 1].push(word);
		word = '';
	};
	const split = () => {
		flush();
		if (segments[segments.length - 1].length) segments.push([]);
	};
	const skipQuoted = (j) => {
		const q = command[j];
		for (j++; j < n && command[j] !== q; j++) if (q === '"' && command[j] === '\\') j++;
		return j + 1;
	};
	// The index past a `$( … )` (nesting counted, quoted parentheses skipped) or a backtick span at j.
	const skipSubstitution = (j) => {
		if (command[j] === '`') {
			for (j++; j < n && command[j] !== '`'; j++) if (command[j] === '\\') j++;
			return Math.min(j + 1, n);
		}
		let depth = 0;
		for (j++; j < n; j++) {
			if (command[j] === "'" || command[j] === '"') j = skipQuoted(j) - 1;
			else if (command[j] === '\\') j++;
			else if (command[j] === '(') depth++;
			else if (command[j] === ')' && --depth === 0) return j + 1;
		}
		return n;
	};
	const isBreak = (ch) => /[\s;|&()<>`]/.test(ch);

	while (i < n) {
		const c = command[i];
		if (c === '\\') {
			if (command[i + 1] !== '\n') word += command[i + 1] ?? '';
			i += 2;
		} else if (quoted && (c === "'" || c === '"')) {
			const end = skipQuoted(i);
			const body = command.slice(i + 1, end - 1);
			word += c === '"' ? body.replace(/\\([\\"$`\n])/g, '$1') : body;
			i = end;
		} else if (quoted && (c === '`' || (c === '$' && command[i + 1] === '('))) {
			const end = skipSubstitution(i);
			word += command.slice(i, end);
			i = end;
		} else if (c === "'" || c === '"') {
			flush();
			i = skipQuoted(i);
		} else if (c === '#' && !word && (i === 0 || isBreak(command[i - 1]))) {
			while (i < n && command[i] !== '\n') i++;
		} else if (c === '\n') {
			split();
			i++;
			for (const delim of pending.splice(0)) {
				while (i < n) {
					const eol = command.indexOf('\n', i);
					const line = command.slice(i, eol === -1 ? n : eol);
					i = eol === -1 ? n : eol + 1;
					if (line.replace(/^[ \t]+/, '') === delim) break;
				}
			}
		} else if (c === '<' && command.startsWith('<<', i) && command[i + 2] !== '<' &&
			/^<<-?[ \t]*(['"]?)[A-Za-z_]\w*\1/.test(command.slice(i))) {
			const m = command.slice(i).match(/^<<-?[ \t]*(['"]?)([A-Za-z_]\w*)\1/);
			flush();
			pending.push(m[2]);
			i += m[0].length;
		} else if (c === '<' || c === '>' || (c === '&' && command[i + 1] === '>')) {
			// A redirect and its target: a file descriptor and a filename, never a tool.
			if (/^\d+$/.test(word)) word = '';
			flush();
			while (i < n && /[<>&|]/.test(command[i]) && !(command[i] === '|' && command[i - 1] !== '>')) i++;
			while (i < n && (command[i] === ' ' || command[i] === '\t')) i++;
			while (i < n && !isBreak(command[i])) {
				if (command[i] === "'" || command[i] === '"') i = skipQuoted(i);
				else i += command[i] === '\\' ? 2 : 1;
			}
		} else if (/[;|&()`]/.test(c)) {
			if (c === '(' && word.endsWith('$')) word = word.slice(0, -1);
			split();
			i++;
		} else if (c === ' ' || c === '\t') {
			flush();
			i++;
		} else {
			word += c;
			i++;
		}
	}
	flush();
	return segments.filter((words) => words.length);
}

// Ordered: more-specific shapes BEFORE their prefixes, first match wins.
// `test` outranks `typecheck` so a chained `typecheck && … && test:run` gets
// the vitest summarizer, which can condense from output alone — the typecheck
// summarizer needs pnpm -r workspace prefixes that scoped/chained runs lack.
const CLASSIFIERS = [
	['test', /\bvitest\b|\bpytest\b|\btest:run\b|\btest\b/],
	['typecheck', /\b(typecheck|type-check|svelte-check)\b|\btsc\b/],
	['lint', /\beslint\b|\blint(?::css|:fix)?\b/],
	['build', /\bvite\s+build\b|\bbuild\b/],
	['check', /\bcheck(?:-all|:watch)?\b/],
	['format', /\bprettier\b|\bformat(?::check)?\b/],
];

// Words ahead of a command's program that run nothing themselves.
export const PREFIX_WORD = /^(?:then|do|else|elif|if|while|until|time|sudo|!|\{|\}|fi|done|esac)$/;
const ASSIGNMENT = /^[A-Za-z_][A-Za-z0-9_]*=/;
// Programs that print nothing on success, so a chain through them loses no output to a summary.
const SILENT_PROGRAM = /^(?:cd|export|set|unset|true|:)$/;
// A path, a filename or an option names no tool: `sh tests/x.test.sh`, `git log --format=%B`.
const isToolWord = (w) => !w.includes('/') && !w.startsWith('-') && !/\.(?:sh|mjs|cjs|js|ts|tsx|json|md|txt|log|ya?ml)$/.test(w);
// Programs whose arguments name the script or tool they run. Any other program's arguments are
// data: `grep -rn check .` searches for a word. block-truncated-verify.sh carries the same list.
const RUNNER = /^(?:pnpm|npm|yarn|bun|bunx|npx|pnpx|deno|vite|make|just|task|turbo|nx|cargo|go|mise|env|nohup|nice|timeout|xargs|command|python|python3|uv|poetry|pipenv)$/;
// A command run with one of these writes files and verifies nothing: `prettier --write .`, `eslint --fix`.
const WRITE_OPTION = /^(?:--write|--fix)$/;

const kindOf = (words) => CLASSIFIERS.find(([, re]) => re.test(words))?.[0] ?? null;

// The kind of verification run a command is, or null. A summary replaces the WHOLE output, so a
// chain is one only when every command in it is a verification run or prints nothing: in
// `pnpm test && git diff --stat`, the diff is output no summarizer knows about.
export function classify(command) {
	const kinds = new Set();
	for (const words of commandSegments(command)) {
		let i = 0;
		while (i < words.length && (PREFIX_WORD.test(words[i]) || ASSIGNMENT.test(words[i]))) i++;
		if (i === words.length || SILENT_PROGRAM.test(words[i])) continue;
		// A lookup names a tool without running it: `command -v tsc`, `which tsc`.
		const isLookup =
			/^(?:which|type|whereis)$/.test(words[i]) || (words[i] === 'command' && /^-[A-Za-z]*[vV]/.test(words[i + 1] ?? ''));
		const named = RUNNER.test(words[i]) ? words.slice(i) : [words[i]];
		const kind = isLookup || words.some((w) => WRITE_OPTION.test(w)) ? null : kindOf(named.filter(isToolWord).join(' '));
		if (!kind) return null;
		kinds.add(kind);
	}
	return CLASSIFIERS.map(([kind]) => kind).find((kind) => kinds.has(kind)) ?? null;
}

// ─── failure detection ──────────────────────────────────────────────────────
// A numeric exit is authoritative both ways. Signatures decide only when there is
// none (Claude Code's PostToolUse payload carries none), and only match on real
// failures, never on clean output.
// Starts its line, as bash ("x.sh: line 12: syntax error") and dash ("x.sh: 12: Syntax error:")
// print it, so a test name that quotes one is no failure. Only a path from / or . may hold a space.
const SHELL_SYNTAX_ERROR =
	/^(?:\.{0,2}\/[^:\n]*|[^\s:]+): (?:(?:[^\s:]+: )?line \d+: syntax error\b|\d+: (?:[^:\n]+: )?Syntax error:)/m;
const FAILURE_SIGNATURES = [
	SHELL_SYNTAX_ERROR,
	/ERR_PNPM_RECURSIVE_RUN_FIRST_FAIL/,
	/\bELIFECYCLE\b/,
	/Exit status [1-9]/,
	/\bExit code [1-9]/, // harness transcript marker
	/\b[1-9]\d* failed\b/, // vitest "Tests 1 failed" — "0 failed" is a pass
	/error TS\d+/, // tsc
	/svelte-check found [1-9]/, // "found 0 errors" is a pass
	/✖\s*[1-9]\d* problems?/, // eslint — "0 problems" is a pass
	/\b[1-9]\d* problems? \(\d+ errors?/, // eslint alt
	/error during build/i,
	/Build failed/i,
];

const hasFailureSignature = (text) => FAILURE_SIGNATURES.some((re) => re.test(text));

export function detectFailure(text, exit) {
	if (typeof exit === 'number') return exit !== 0;
	return hasFailureSignature(text);
}

// ─── text helpers ────────────────────────────────────────────────────────
const stripAnsi = (s) => s.replace(/\x1b\[[0-9;]*m/g, '');

// Recursive-run package managers often prefix each line with "<workspace> <script>: ".
const WS_PREFIX = /^(\S+)\s+(test:run|typecheck|lint(?::css|:fix)?|build|check|format(?::check)?):\s?/;
const stripWsPrefix = (line) => line.replace(WS_PREFIX, '');

// Noise that carries no diagnostic signal.
const NOISE = [
	/^objc\[\d+\]:/, // macOS libvips dup-class warning
	/Class \w+ is implemented in both/,
	/This may cause spurious casting failures/,
	/^> \S+@\S+ /, // npm/pnpm script echo: "> pkg@0.0.0 test"
	/^> (?:pnpm|vitest|eslint|vite|tsc|svelte-kit|drizzle)\b/,
	/^Scope: \d+ of \d+ workspace/,
	/^\s*at (?:async )?\S+ \(node:internal/, // node internal frames
	/node_modules\/\.pnpm\//, // dependency stack frames
	/\[hook\]/, // our own other hooks
	/Run npm run preview/,
	/adapter-auto/,
	/Could not detect a supported production environment/,
];

const isNoise = (line) => NOISE.some((re) => re.test(line));

function cleanLines(text) {
	return stripAnsi(text)
		.split('\n')
		.map((l) => l.replace(/\s+$/, ''))
		.map(stripWsPrefix)
		.filter((l) => !isNoise(l));
}

// Collapse runs of blank lines to a single blank.
function collapseBlanks(lines) {
	const out = [];
	for (const l of lines) {
		if (l.trim() === '' && out.length && out[out.length - 1].trim() === '') continue;
		out.push(l);
	}
	while (out.length && out[0].trim() === '') out.shift();
	while (out.length && out[out.length - 1].trim() === '') out.pop();
	return out;
}

// Per-kind diagnostic line matchers (used to prioritise signal on failure).
const DIAGNOSTIC = {
	test: [
		/\bFAIL\b/,
		/^\s*[×✗]/,
		/AssertionError|TypeError|ReferenceError|SyntaxError|Error:/,
		SHELL_SYNTAX_ERROR,
		/\b\d+ passed, \d+ failed\b/, // a per-file count line: "foo.test.sh: 10 passed, 1 failed"
		/\bexpected\b.*\bto\b/,
		/^\s*[-+]\s*(Expected|Received)/,
		/\.(ts|js|svelte|mjs):\d+/,
		/Test Files|^\s*Tests\b/,
		/^\s*→/,
	],
	typecheck: [/error TS\d+/, /svelte-check found/, /Error:/, /\.(ts|svelte):\d+/, /^\s*Error\b/],
	lint: [
		/^\s*\d+:\d+\s+(error|warning)/,
		/✖|✗/,
		/\d+ problems?/,
		/\/.+\.(ts|svelte|js|mjs)$/,
		/^\S+\.(ts|svelte|js|mjs)$/,
	],
	build: [/error|Error|failed|Failed/, /\.(ts|svelte|js):\d+/],
	check: [
		/error TS\d+/,
		/svelte-check found/,
		/^\s*\d+:\d+\s+(error|warning)/,
		/Error:/,
		/✖/,
		/\d+ problems?/,
		/\.(ts|svelte|js):\d+/,
	],
	format: [/\[error\]/, /Error:/, /SyntaxError/],
};

export function formatFailure(kind, text) {
	const cap = MAX_FAIL_LINES[kind] ?? MAX_FAIL_LINES.default;
	const lines = collapseBlanks(cleanLines(text));
	if (!lines.length) return null;

	const matchers = DIAGNOSTIC[kind] ?? [];
	const diag = lines.filter((l) => matchers.some((re) => re.test(l)));
	const chosen = (diag.length ? diag : lines.filter((l) => l.trim())).slice();

	const capped = chosen.slice(0, cap);
	const omitted = chosen.length - capped.length;
	let out = `✗ ${kind} failed — first diagnostics:\n` + capped.join('\n');
	if (omitted > 0) out += `\n… (${omitted} more line${omitted > 1 ? 's' : ''} trimmed)`;
	return out;
}

// ─── success summaries ────────────────────────────────────────────────────
// Parse per-workspace vitest summary blocks. Works for both a monorepo run
// ("apps/web test:run:  Test Files 3 passed (3)") and a single/filtered run.
function summarizeTestSuccess(text) {
	const raw = stripAnsi(text).split('\n');
	const ws = new Map(); // workspace -> { files, tests, dur }
	let single = { files: null, tests: null, dur: null };
	let sawSingle = false;

	for (const line of raw) {
		const m = line.match(WS_PREFIX);
		const name = m ? m[1] : null;
		const body = m ? line.slice(m[0].length) : line;

		const files = body.match(/Test Files\s+.*?\((\d+)\)/) || body.match(/Test Files\s+(\d+) passed/);
		const tests = body.match(/^\s*Tests\s+.*?\((\d+)\)/) || body.match(/^\s*Tests\s+(\d+) passed/);
		const dur = body.match(/Duration\s+([\d.]+m?s)/);

		const target = name ? (ws.get(name) ?? {}) : single;
		if (files) target.files = files[1];
		if (tests) target.tests = tests[1];
		if (dur) target.dur = dur[1];
		if (name && (files || tests || dur)) ws.set(name, target);
		if (!name && (files || tests || dur)) sawSingle = true;
	}

	if (ws.size) {
		const lines = [...ws.entries()].map(([name, v]) => {
			const parts = [];
			if (v.files) parts.push(`${v.files} file${v.files === '1' ? '' : 's'}`);
			if (v.tests) parts.push(`${v.tests} test${v.tests === '1' ? '' : 's'}`);
			const dur = v.dur ? ` (${v.dur})` : '';
			return `${name}: ${parts.join(', ') || 'passed'} passed${dur}`;
		});
		return `✓ tests passed\n${lines.join('\n')}`;
	}
	if (sawSingle && (single.files || single.tests)) {
		const parts = [];
		if (single.files) parts.push(`${single.files} file${single.files === '1' ? '' : 's'}`);
		if (single.tests) parts.push(`${single.tests} test${single.tests === '1' ? '' : 's'}`);
		const dur = single.dur ? ` (${single.dur})` : '';
		return `✓ tests passed — ${parts.join(', ')}${dur}`;
	}
	return null;
}

function countWorkspaces(text, script) {
	const names = new Set();
	const re = new RegExp(`^(\\S+)\\s+${script}:`);
	for (const line of stripAnsi(text).split('\n')) {
		const m = line.match(re);
		if (m) names.add(m[1]);
	}
	return names.size;
}

// Success handlers are EVIDENCE-GATED: they return null unless the output
// contains concrete markers of a real run. This is what keeps the (deliberately
// over-eager) gate from clobbering an unrelated command that merely *mentions*
// "test"/"build"/etc. — no markers ⇒ emit nothing ⇒ output left untouched.
function summarizeTypecheckSuccess(text) {
	const n = countWorkspaces(text, 'typecheck');
	if (n) return `✓ typecheck passed — ${n} workspace${n > 1 ? 's' : ''}, 0 errors`;
	if (/svelte-check found 0 (?:errors|error)/.test(text)) return '✓ typecheck passed — 0 errors';
	return null;
}

function summarizeLintSuccess(text) {
	const n = countWorkspaces(text, 'lint(?::\\w+)?');
	return n ? `✓ lint passed — ${n} workspace${n > 1 ? 's' : ''}, 0 problems` : null;
}

function summarizeBuildSuccess(text) {
	const clean = stripAnsi(text);
	const built = clean.match(/built in ([\d.]+m?s)/);
	const outputs = (clean.match(/^\s*\S+\s+[\d.]+\s*[kKmM]?B\s*$/gm) || []).length;
	if (!built && !outputs) return null; // no build markers → not a real build run
	const bits = [];
	if (built) bits.push(`built in ${built[1]}`);
	if (outputs) bits.push(`${outputs} output files`);
	return `✓ build passed (${bits.join(', ')})`;
}

export function summarizeSuccess(kind, text) {
	switch (kind) {
		case 'test':
			return summarizeTestSuccess(text); // may return null → emit nothing
		case 'typecheck':
			return summarizeTypecheckSuccess(text);
		case 'lint':
			return summarizeLintSuccess(text);
		case 'build':
			return summarizeBuildSuccess(text);
		case 'check':
			// Root `check` = typecheck + lint(:fix) + lint:css + format; only summarize
			// if we can see it actually ran. Strip ANSI first — pnpm colorizes the
			// workspace/script prefixes, which splits `typecheck:` across escape codes.
			// `COMPLETED n FILES` is svelte-check's machine-output success marker.
			return /svelte-check found|COMPLETED \d+ FILES|(^|\n)\S+\s+(typecheck|lint):/.test(stripAnsi(text))
				? '✓ check passed (typecheck + lint + format)'
				: null;
		case 'format':
			// Prettier prints "<file> <N>ms" / "(unchanged)" per file on --write.
			return /\d+ms\s*$|\(unchanged\)/m.test(text) ? '✓ format passed' : null;
		default:
			return null;
	}
}

// The summary for a verification command's output, or null when the command is not one or its
// output carries nothing recognizable — null means leave the output untouched.
export function summarize(command, out) {
	const kind = classify(command);
	if (!kind) return null;
	if (detectFailure(out.text, out.exit)) return formatFailure(kind, out.text);
	// An exit 0 whose output carries a failure signature: neither summary would be true of it.
	if (hasFailureSignature(out.text)) return null;
	return summarizeSuccess(kind, out.text);
}
