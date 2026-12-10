const VERSION = '0.57.3';

// why: the list and its order are the comment-style reminder hook's; a change here parts the two
const DIRECTIVE = /^(eslint-disable|eslint-enable|@ts-ignore|@ts-expect-error|@ts-nocheck|prettier-ignore|stylelint-disable|shellcheck |noqa|type: ignore|pragma:|fmt:|pylint:|mypy:|istanbul ignore|c8 ignore|v8 ignore|<reference|webpackChunkName|webpackPrefetch|webpackPreload|@vite-ignore)/;

// why: the awk trims only spaces and tabs, so any other white space is comment text
function trim(s) {
	return s.replace(/^[ \t]+/, '').replace(/[ \t]+$/, '');
}

function eol(s) {
	return s.replace(/[ \t\r]+$/, '');
}

function body(line) {
	let t = trim(line);
	t = trim(t.replace(/^[{]/, ''));
	t = t.replace(/\*+\/[ \t]*[}]?$/, '');
	t = t.replace(/^\/\/+/, '');
	t = t.replace(/^\/\*+/, '');
	t = t.replace(/^\*+/, '');
	return trim(t);
}

function isDirective(text) {
	return DIRECTIVE.test(text);
}

function isDirectiveLine(line) {
	const l = eol(line);
	if (trim(l).charAt(0) === '*') return false;
	return isDirective(body(l));
}

// why: what follows a block comment's close is code, so it names no rule
function fitsDirective(line) {
	let t = trim(eol(line));
	if (t.charAt(0) === '{') t = trim(t.slice(1));
	const e = t.slice(0, 2) === '/*' ? t.indexOf('*/', 2) : -1;
	if (e >= 0) t = t.slice(0, e + 2);
	const b = body(t);
	if (!isDirective(b)) return false;
	if (/^eslint-disable/.test(b)) {
		const r = trim(b.replace(/^eslint-disable(-next-line|-line)?/, ''));
		if (r === '' || r.slice(0, 2) === '--') return false;
	}
	return true;
}

function fitsReason(line) {
	let t = trim(eol(line));
	let c;
	if (t.slice(0, 2) === '//') {
		c = t.slice(2);
	} else {
		const jsx = t.charAt(0) === '{';
		if (jsx) t = trim(t.slice(1));
		if (t.slice(0, 2) !== '/*') return false;
		const e = t.slice(2).indexOf('*/');
		if (e < 0) return false;
		c = t.slice(2, 2 + e);
		if (trim(t.slice(e + 4)) !== (jsx ? '}' : '')) return false;
	}
	if (c.charAt(0) === ' ') c = c.slice(1);
	c = c.replace(/[ \t]+$/, '');
	return c.slice(0, 5) === 'why: ';
}

function hasDocShape(line) {
	const t = trim(eol(line));
	if (t.length < 6 || t.slice(0, 3) !== '/**' || t.slice(-2) !== '*/') return false;
	const c = t.slice(3, t.length - 2);
	if (c.includes('*/') || c.charAt(0) === '/') return false;
	return trim(c) !== '';
}

function startsWithExport(line) {
	const t = line.replace(/^[ \t]+/, '');
	if (t.slice(0, 6) !== 'export') return false;
	const c = t.charAt(6);
	return c === '' || (!/[A-Za-z0-9_]/.test(c) && c !== '$');
}

// why: a RegExp made from a glob can backtrack on many stars; this walk's time is glob times path
function globMatches(glob, path) {
	const tok = [];
	for (let i = 0; i < glob.length; ) {
		if (glob.slice(i, i + 2) === '**') {
			let k = i + 2;
			while (glob.charAt(k) === '*') k += 1;
			if (glob.charAt(k) === '/' && (i === 0 || glob.charAt(i - 1) === '/')) {
				tok.push('**/');
				i = k + 1;
			} else {
				tok.push('**');
				i = k;
			}
		} else {
			tok.push(glob.charAt(i));
			i += 1;
		}
	}
	const n = path.length;
	let cur = new Array(n + 1).fill(false);
	cur[0] = true;
	for (const t of tok) {
		const nxt = new Array(n + 1).fill(false);
		if (t === '**') {
			let any = false;
			for (let j = 0; j <= n; j++) {
				if (cur[j]) any = true;
				nxt[j] = any;
			}
		} else if (t === '**/') {
			let any = false;
			for (let j = 0; j <= n; j++) {
				nxt[j] = cur[j] || (any && path.charAt(j - 1) === '/');
				if (cur[j]) any = true;
			}
		} else if (t === '*') {
			nxt[0] = cur[0];
			for (let j = 1; j <= n; j++) nxt[j] = cur[j] || (nxt[j - 1] && path.charAt(j - 1) !== '/');
		} else {
			for (let j = 1; j <= n; j++) nxt[j] = cur[j - 1] && path.charAt(j - 1) === t;
		}
		cur = nxt;
	}
	return cur[n];
}

function fitOf(lines, trailing, isPublic) {
	if (lines.length !== 1) return 0;
	if (fitsDirective(lines[0]) || fitsReason(lines[0])) return 1;
	if (!trailing && isPublic && hasDocShape(lines[0])) return 2;
	return 0;
}

function kindOf(lines) {
	if (lines.length === 1 && isDirective(body(eol(lines[0])))) return 'directive';
	const t = lines[0];
	if (t.slice(0, 3) === '/**' && t.charAt(3) !== '/') return 'docComment';
	return 'comment';
}

function isAbsolute(p) {
	return p.charAt(0) === '/' || /^[A-Za-z]:[/]/.test(p);
}

function segments(p) {
	return p.split('/').filter((s) => s !== '' && s !== '.');
}

function relativePath(filename, cwd) {
	const f = String(filename).replace(/\\/g, '/');
	const c = String(cwd || '').replace(/\\/g, '/');
	if (!isAbsolute(f) || !isAbsolute(c)) return segments(f).join('/');
	const fs = segments(f);
	const cs = segments(c);
	let k = 0;
	while (k < fs.length && k < cs.length && fs[k] === cs[k]) k++;
	return [...cs.slice(k).map(() => '..'), ...fs.slice(k)].join('/');
}

const rule = {
	meta: {
		type: 'suggestion',
		docs: {
			description: 'Require every comment to fit one of the three forms of the agentic comment mode',
		},
		schema: [
			{
				type: 'object',
				properties: {
					publicEntries: { type: 'array', items: { type: 'string' } },
				},
				additionalProperties: false,
			},
		],
		messages: {
			comment:
				'This comment fits no form: one line, either a "why: " reason, a /** … */ doc comment directly above an export of a public entry file, or a listed tool directive. Delete it, or rewrite it as one of the three.',
			docComment:
				'A doc comment fits only as one /** … */ line directly above a line that starts with export, in a public entry file.',
			directive: 'An eslint-disable comment names the rules it disables.',
		},
	},
	create(context) {
		const sourceCode = context.sourceCode;
		const options = context.options[0] || {};
		const globs = options.publicEntries || [];
		const rel = relativePath(context.filename, context.cwd);
		const isPublic = globs.some((g) => globMatches(g, rel));

		function scan() {
			const lines = sourceCode.lines;
			const starting = new Map();
			for (const c of sourceCode.getAllComments()) {
				if (c.type !== 'Line' && c.type !== 'Block') continue;
				const at = c.loc.start.line;
				if (!starting.has(at)) starting.set(at, []);
				starting.get(at).push(c);
			}
			for (const list of starting.values()) list.sort((a, b) => a.loc.start.column - b.loc.start.column);

			const waiting = [];
			let block = { lines: [], comments: [], trailing: false };
			let open = null;
			let under = null;

			function report(comments, kind) {
				const first = comments[0];
				const last = comments[comments.length - 1];
				context.report({ loc: { start: first.loc.start, end: last.loc.end }, messageId: kind });
			}

			function note(text, comments) {
				block.lines.push(trim(text));
				for (const c of comments) block.comments.push(c);
			}

			function flush() {
				if (block.lines.length === 0) return;
				under = null;
				const fit = fitOf(block.lines, block.trailing, isPublic);
				if (fit === 0) report(block.comments, kindOf(block.lines));
				if (fit === 2) {
					waiting.push(block);
					under = block;
				}
				block = { lines: [], comments: [], trailing: false };
			}

			function anchor(line) {
				if (under && under.under === undefined) under.under = line;
				under = null;
			}

			function codeLine(line, from, comments) {
				let pick = null;
				for (const c of comments) {
					if (c.loc.start.column < from) continue;
					if (c.type === 'Line' || c.loc.end.line > c.loc.start.line) {
						pick = c;
						break;
					}
					if (trim(eol(line.slice(c.loc.end.column))) === '') {
						pick = c;
						break;
					}
					// why: a reason or doc comment before code fits no form; a directive such as webpackChunkName sits in a call
					const text = line.slice(c.loc.start.column, c.loc.end.column);
					if (!fitsDirective(text)) report([c], kindOf([text]));
				}
				if (!pick) return;
				const col = pick.loc.start.column;
				if (trim(line.slice(from, col)) !== '') block.trailing = true;
				note(line.slice(col), [pick]);
				if (pick.loc.end.line > pick.loc.start.line) open = pick;
				else flush();
			}

			const count = lines.length + 1;
			for (let i = 1; i <= count; i++) {
				const line = i <= lines.length ? lines[i - 1] : '';
				const comments = starting.get(i) || [];
				if (open) {
					if (open.loc.end.line > i) {
						note(line, []);
						continue;
					}
					const end = open.loc.end.column;
					note(line.slice(0, end), []);
					open = null;
					flush();
					if (trim(line.slice(end)) !== '') codeLine(line, end, comments);
					continue;
				}
				const first = comments[0];
				const prefix = first ? line.slice(0, first.loc.start.column) : null;
				const startsLine =
					first && (/^[ \t]*$/.test(prefix) || (first.type === 'Block' && /^[ \t]*\{$/.test(prefix)));
				if (startsLine) {
					const last = comments[comments.length - 1];
					const leavesOpen = last.loc.end.line > i;
					if (isDirectiveLine(line) && !leavesOpen) {
						flush();
						anchor(line);
						note(line, [first]);
						flush();
						codeLine(line, first.loc.end.column, comments);
						continue;
					}
					note(line, comments);
					if (leavesOpen) open = last;
					continue;
				}
				flush();
				anchor(line);
				codeLine(line, 0, comments);
			}

			for (const b of waiting) {
				const key = b.lines[0];
				let hits = 0;
				let where = -1;
				for (let k = 0; k < lines.length; k++) {
					if (trim(lines[k]) === key) {
						hits++;
						where = k;
					}
				}
				let fits;
				if (hits === 1) fits = where + 1 < lines.length ? startsWithExport(lines[where + 1]) : false;
				else fits = b.under === undefined ? true : startsWithExport(b.under);
				if (!fits) report(b.comments, 'docComment');
			}
		}

		return {
			Program() {
				scan();
			},
		};
	},
};

export default {
	meta: { name: 'core-workflow-agentic-comments', version: VERSION },
	rules: { 'agentic-comments': rule },
};
