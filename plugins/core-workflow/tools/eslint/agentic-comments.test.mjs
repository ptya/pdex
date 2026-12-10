// Tests for agentic-comments.mjs on ESLint 9 and ESLint 10 (the root devDependencies eslint-9 and
// eslint-10): RuleTester cases per form and per refused kind, the option schema, the directive
// list against comment-forms.awk, and a parity run that lints a fixture set with the rule and
// lists it with the awk's list entry, expecting the same first lines per file.
// Run: node --test plugins/core-workflow/tools/eslint/agentic-comments.test.mjs

import { after, describe, it } from 'node:test';
import assert from 'node:assert/strict';
import { execFileSync, spawnSync } from 'node:child_process';
import { mkdirSync, mkdtempSync, readdirSync, readFileSync, realpathSync, rmdirSync, unlinkSync, writeFileSync } from 'node:fs';
import { createRequire } from 'node:module';
import { tmpdir } from 'node:os';
import { dirname, join, relative } from 'node:path';
import { fileURLToPath, pathToFileURL } from 'node:url';
import plugin from './agentic-comments.mjs';

const HERE = dirname(fileURLToPath(import.meta.url));
const RULE_FILE = join(HERE, 'agentic-comments.mjs');
const AWK_FILE = join(HERE, '../../hooks/scripts/comment-forms.awk');
const RULE_ID = 'local/agentic-comments';
const rule = plugin.rules['agentic-comments'];

// ESLint 10's engines field: ^20.19.0 || ^22.13.0 || >=24.
function nodeRunsEslint10() {
	const [major, minor] = process.versions.node.split('.').map(Number);
	return major >= 24 || (major === 22 && minor >= 13) || (major === 20 && minor >= 19);
}

const MAJORS = [
	{ name: 'eslint-9', skip: false },
	{
		name: 'eslint-10',
		skip: nodeRunsEslint10()
			? false
			: `ESLint 10 needs node ^20.19.0 || ^22.13.0 || >=24, found v${process.versions.node}`,
	},
];
for (const m of MAJORS) if (!m.skip) m.api = await import(m.name);

const LANGUAGE = { ecmaVersion: 'latest', sourceType: 'module' };
const JSX = { ...LANGUAGE, parserOptions: { ecmaFeatures: { jsx: true } } };

function config(globs, extra = {}) {
	return [
		{
			files: ['**/*.js', '**/*.jsx'],
			plugins: { local: plugin },
			rules: { [RULE_ID]: ['error', { publicEntries: globs }] },
			languageOptions: LANGUAGE,
		},
		{ files: ['**/*.jsx'], languageOptions: JSX },
		extra,
	];
}

function ruleLines(api, cwd, path, code, globs, extra) {
	const linter = new api.Linter({ cwd });
	const messages = linter.verify(code, config(globs, extra), join(cwd, path));
	assert.deepEqual(messages.filter((m) => m.fatal), [], `${path} parses`);
	return messages.filter((m) => m.ruleId === RULE_ID).map((m) => m.line);
}

// ── RuleTester cases ─────────────────────────────────────────────────────────────────────────

const PUBLIC = [{ publicEntries: ['src/index.js'] }];

const valid = [
	{ name: 'reason alone', code: '// why: the gateway drops the first call\nconst a = 1;' },
	{ name: 'reason with no space after the sign', code: '//why: the gateway drops the first call' },
	{ name: 'reason last on a code line', code: 'const a = 1; // why: the unit is ms' },
	{ name: 'one-line block reason', code: '/* why: the gateway drops the first call */' },
	{ name: 'one-line block reason last on a code line', code: 'const a = 1; /* why: the unit is ms */' },
	{ name: 'reason ending in a carriage return', code: '// why: the unit is ms\r\nconst a = 1;' },
	{ name: 'JSX reason', code: 'const v = (\n\t<div>\n\t\t{/* why: the list is empty on load */}\n\t</div>\n);', languageOptions: JSX },
	{ name: 'directive naming a rule', code: '// eslint-disable-next-line no-console -- the report goes to stdout\nconsole.log(1);' },
	{ name: 'block directive naming a rule', code: '/* eslint-disable no-alert */\nalert(1);' },
	{ name: 'directive of the list', code: '// @ts-expect-error the fixture has no types\nconst a = 1;' },
	{ name: 'triple-slash reference', code: '/// <reference types="node" />\nconst a = 1;' },
	{ name: 'directive with code after it in a call', code: 'import(/* webpackChunkName: "page" */ "./page.js");' },
	{ name: 'mid-line directive and a trailing reason', code: 'import(/* webpackChunkName: "page" */ "./page.js"); // why: the chunk is the route' },
	{ name: 'reason, directive, reason: three blocks', code: '// why: a\n// eslint-disable-next-line no-console\n// why: b\nconsole.log(1);' },
	{ name: 'shebang', code: '#!/usr/bin/env node\n// why: the CLI runs as a script\nconst a = 1;' },
	{ name: 'no comment', code: 'const a = 1;' },
	{ name: 'doc comment above an export of a public entry file', code: '/** Parses a duration. */\nexport function parse() {}', options: PUBLIC, filename: 'src/index.js' },
	{ name: 'doc comment above an indented export', code: '/** Parses a duration. */\n  export const parse = 1;', options: PUBLIC, filename: 'src/index.js' },
	{ name: '** crosses /', code: '/** Parses a duration. */\nexport const parse = 1;', options: [{ publicEntries: ['src/**'] }], filename: 'src/a/b.js' },
	{ name: '**/ matches no folder', code: '/** Parses a duration. */\nexport const parse = 1;', options: [{ publicEntries: ['src/**/*.js'] }], filename: 'src/a.js' },
	{ name: 'a leading **/ matches no folder', code: '/** Parses a duration. */\nexport const parse = 1;', options: [{ publicEntries: ['**/index.js'] }], filename: 'index.js' },
	{ name: '**/ matches folders', code: '/** Parses a duration. */\nexport const parse = 1;', options: [{ publicEntries: ['src/**/*.js'] }], filename: 'src/a/b/c.js' },
	{ name: '** after a name matches no text', code: '/** Parses a duration. */\nexport const parse = 1;', options: [{ publicEntries: ['src/foo**/bar.js'] }], filename: 'src/foo/bar.js' },
	{ name: '** after a name crosses /', code: '/** Parses a duration. */\nexport const parse = 1;', options: [{ publicEntries: ['src/foo**/bar.js'] }], filename: 'src/fooa/b/bar.js' },
	{ name: 'a leading ***/ matches no folder', code: '/** Parses a duration. */\nexport const parse = 1;', options: [{ publicEntries: ['***/index.js'] }], filename: 'index.js' },
	{ name: '***/ after a / matches no folder', code: '/** Parses a duration. */\nexport const parse = 1;', options: [{ publicEntries: ['src/***/a.js'] }], filename: 'src/a.js' },
	{ name: '***/ after a / crosses /', code: '/** Parses a duration. */\nexport const parse = 1;', options: [{ publicEntries: ['src/***/a.js'] }], filename: 'src/b/c/a.js' },
	{ name: 'block directive naming a rule, code after it', code: '/* eslint-disable-next-line no-console -- the report */ code();\nconsole.log(1);' },
	{ name: 'JSX directive naming a rule, JSX after it', code: 'const v = (\n\t<div>\n\t\t{/* eslint-disable-next-line no-console */} <span />\n\t</div>\n);', languageOptions: JSX },
	{ name: 'option: empty object', code: '// why: x', options: [{}] },
	{ name: 'option: empty list', code: '// why: x', options: [{ publicEntries: [] }] },
];

const invalid = [
	{ name: 'prose comment', code: '// Retries three times.\nconst a = 1;', errors: [{ messageId: 'comment', line: 1 }] },
	{ name: 'two reason lines are one block', code: '// why: a\n// why: b\nconst a = 1;', errors: [{ messageId: 'comment', line: 1 }] },
	{ name: 'a one-line block comment joins the line under it', code: '/* why: a */\n// why: b', errors: [{ messageId: 'comment', line: 1 }] },
	{ name: 'multi-line block comment', code: '/* first\n   second */\nconst a = 1;', errors: [{ messageId: 'comment', line: 1 }] },
	{ name: 'blocks separated by code', code: '// one\nconst a = 1;\n// two', errors: [{ messageId: 'comment', line: 1 }, { messageId: 'comment', line: 3 }] },
	{ name: 'trailing prose', code: 'const a = 1; // the unit is ms', errors: [{ messageId: 'comment', line: 1 }] },
	{ name: 'reason before code', code: '/* why: the unit is ms */ const a = 1;', errors: [{ messageId: 'comment', line: 1 }] },
	{ name: 'reason with two spaces', code: '//  why: x', errors: [{ messageId: 'comment', line: 1 }] },
	{ name: 'reason in upper case', code: '// Why: x', errors: [{ messageId: 'comment', line: 1 }] },
	{ name: 'reason with no text', code: '// why: ', errors: [{ messageId: 'comment', line: 1 }] },
	{ name: 'block comment with code after it in a call', code: 'f(/* force */ true);', errors: [{ messageId: 'comment', line: 1 }] },
	{ name: 'mid-line block comment and trailing prose: one report each', code: 'f(/* x */ a); // prose', errors: [{ messageId: 'comment', line: 1, column: 3 }, { messageId: 'comment', line: 1, column: 15 }] },
	{ name: 'mid-line block comment before a trailing reason', code: 'f(/* x */ a); // why: the unit is ms', errors: [{ messageId: 'comment', line: 1, column: 3 }] },
	{ name: 'a note after a directive, code after it', code: '/* istanbul ignore next */ /* note */ code();', errors: [{ messageId: 'comment', line: 1, column: 28 }] },
	{ name: 'two comments that start a line are one block', code: '/* x */ // prose\nconst a = 1;', errors: [{ messageId: 'comment', line: 1, column: 1 }] },
	{ name: 'directive outside the list', code: '// tslint:disable', errors: [{ messageId: 'comment', line: 1 }] },
	{ name: 'directive name inside prose', code: '// see @ts-ignore in the docs', errors: [{ messageId: 'comment', line: 1 }] },
	{ name: 'separator', code: '// ----------\nconst a = 1;', errors: [{ messageId: 'comment', line: 1 }] },
	{ name: 'empty comment', code: '//\nconst a = 1;', errors: [{ messageId: 'comment', line: 1 }] },
	{ name: 'bare eslint-disable line comment', code: '// eslint-disable', errors: [{ messageId: 'directive', line: 1 }] },
	{ name: 'bare eslint-disable-next-line', code: '// eslint-disable-next-line\nconst a = 1;', errors: [{ messageId: 'directive', line: 1 }] },
	{ name: 'eslint-disable-next-line with a reason and no rule', code: '// eslint-disable-next-line -- the report\nconst a = 1;', errors: [{ messageId: 'directive', line: 1 }] },
	{ name: 'block eslint-disable-next-line, code after it', code: '/* eslint-disable-next-line */ code();\nconst a = 1;', errors: [{ messageId: 'directive', line: 1 }] },
	{ name: 'block eslint-disable-next-line with a reason and no rule, code after it', code: '/* eslint-disable-next-line -- the report */ code();\nconst a = 1;', errors: [{ messageId: 'directive', line: 1 }] },
	{ name: 'JSX eslint-disable-next-line, JSX after it', code: 'const v = (\n\t<div>\n\t\t{/* eslint-disable-next-line */} <span />\n\t</div>\n);', languageOptions: JSX, errors: [{ messageId: 'directive', line: 3 }] },
	{ name: 'doc comment in a file that is no public entry', code: '/** Parses a duration. */\nexport const parse = 1;', errors: [{ messageId: 'docComment', line: 1 }] },
	{ name: 'doc comment above no export', code: '/** Parses a duration. */\nconst parse = 1;', options: PUBLIC, filename: 'src/index.js', errors: [{ messageId: 'docComment', line: 1 }] },
	{ name: 'doc comment with a line between it and the export', code: '/** Parses a duration. */\n\nexport const parse = 1;', options: PUBLIC, filename: 'src/index.js', errors: [{ messageId: 'docComment', line: 1 }] },
	{ name: 'doc comment above an exported-looking name', code: '/** Parses a duration. */\nexported = 1;', options: PUBLIC, filename: 'src/index.js', errors: [{ messageId: 'docComment', line: 1 }] },
	{ name: 'doc comment at the end of a code line', code: 'export const parse = 1; /** Parses a duration. */', options: PUBLIC, filename: 'src/index.js', errors: [{ messageId: 'docComment', line: 1 }] },
	{ name: 'multi-line doc comment', code: '/**\n * Parses a duration.\n */\nexport const parse = 1;', options: PUBLIC, filename: 'src/index.js', errors: [{ messageId: 'docComment', line: 1 }] },
	{ name: 'doc comment of a path the glob does not match', code: '/** Parses a duration. */\nexport const parse = 1;', options: PUBLIC, filename: 'src/other.js', errors: [{ messageId: 'docComment', line: 1 }] },
	{ name: '**/ matches whole folders only', code: '/** Parses a duration. */\nexport const parse = 1;', options: [{ publicEntries: ['src/**/a.js'] }], filename: 'src/xa.js', errors: [{ messageId: 'docComment', line: 1 }] },
	{ name: 'a leading **/ matches whole folders only', code: '/** Parses a duration. */\nexport const parse = 1;', options: [{ publicEntries: ['**/index.js'] }], filename: 'xindex.js', errors: [{ messageId: 'docComment', line: 1 }] },
	{ name: 'the / after ** after a name is a literal /', code: '/** Parses a duration. */\nexport const parse = 1;', options: [{ publicEntries: ['src/foo**/bar.js'] }], filename: 'src/foobar.js', errors: [{ messageId: 'docComment', line: 1 }] },
	{ name: 'the / after ** after a name is a literal /, at the start', code: '/** Parses a duration. */\nexport const parse = 1;', options: [{ publicEntries: ['a**/b.js'] }], filename: 'ab.js', errors: [{ messageId: 'docComment', line: 1 }] },
	{ name: 'a leading ***/ matches whole folders only', code: '/** Parses a duration. */\nexport const parse = 1;', options: [{ publicEntries: ['***/index.js'] }], filename: 'xindex.js', errors: [{ messageId: 'docComment', line: 1 }] },
	{ name: 'the / after *** after a name is a literal /', code: '/** Parses a duration. */\nexport const parse = 1;', options: [{ publicEntries: ['src/foo***/bar.js'] }], filename: 'src/foobar.js', errors: [{ messageId: 'docComment', line: 1 }] },
	{ name: '* does not cross /', code: '/** Parses a duration. */\nexport const parse = 1;', options: [{ publicEntries: ['src/*.js'] }], filename: 'src/a/b.js', errors: [{ messageId: 'docComment', line: 1 }] },
	{ name: 'a glob matches the whole path', code: '/** Parses a duration. */\nexport const parse = 1;', options: [{ publicEntries: ['index.js'] }], filename: 'src/index.js', errors: [{ messageId: 'docComment', line: 1 }] },
	{ name: 'JSX comment that is no reason', code: 'const v = (\n\t<div>\n\t\t{/* the list */}\n\t</div>\n);', languageOptions: JSX, errors: [{ messageId: 'comment', line: 3 }] },
];

for (const major of MAJORS) {
	describe(`${major.name}: RuleTester`, { skip: major.skip }, () => {
		if (major.skip) return;
		const { RuleTester } = major.api;
		RuleTester.describe = describe;
		RuleTester.it = it;
		RuleTester.itOnly = it.only;
		new RuleTester({ languageOptions: LANGUAGE }).run('agentic-comments', rule, { valid, invalid });
	});
}

// ── The rule's shape and its options ─────────────────────────────────────────────────────────

describe('rule meta', () => {
	it('is a suggestion with no fix and no suggestion', () => {
		assert.equal(rule.meta.type, 'suggestion');
		assert.equal(rule.meta.fixable, undefined);
		assert.equal(rule.meta.hasSuggestions, undefined);
		assert.equal(rule.meta.defaultOptions, undefined);
		assert.deepEqual(Object.keys(rule.meta.messages).sort(), ['comment', 'directive', 'docComment']);
	});
	it('is the plugin of one rule', () => {
		assert.deepEqual(Object.keys(plugin.rules), ['agentic-comments']);
		assert.equal(typeof plugin.meta.name, 'string');
		assert.equal(plugin.meta.version, readFileSync(RULE_FILE, 'utf8').match(/^const VERSION = '([0-9.]+)';\n/)?.[1]);
	});
	it('names no file and no project in a message', () => {
		for (const text of Object.values(rule.meta.messages)) assert.doesNotMatch(text, /\.(m?js|awk|md)\b|core-workflow/);
	});
});

for (const major of MAJORS) {
	describe(`${major.name}: option schema`, { skip: major.skip }, () => {
		const refused = [
			[{ publicEntries: 'src/index.js' }],
			[{ publicEntries: [1] }],
			[{ publicEntries: ['src/index.js'], other: true }],
			[{}, {}],
			['src/index.js'],
		];
		for (const options of refused) {
			it(`refuses ${JSON.stringify(options)}`, () => {
				const linter = new major.api.Linter();
				const cfg = [{ plugins: { local: plugin }, rules: { [RULE_ID]: ['error', ...options] } }];
				assert.throws(() => linter.verify('const a = 1;', cfg, 'a.js'), /agentic-comments/);
			});
		}
		for (const options of [[], [{}], [{ publicEntries: [] }], [{ publicEntries: ['src/**'] }]]) {
			it(`takes ${JSON.stringify(options)}`, () => {
				const linter = new major.api.Linter();
				const cfg = [{ plugins: { local: plugin }, rules: { [RULE_ID]: ['error', ...options] } }];
				assert.deepEqual(linter.verify('const a = 1;', cfg, 'a.js'), []);
			});
		}
	});
}

// ── The directive list is the awk's ──────────────────────────────────────────────────────────

// The alternation of the first /^(…)/ the file holds after the given prefix.
function alternation(file, prefix) {
	const text = readFileSync(file, 'utf8');
	const at = text.indexOf(prefix);
	assert.notEqual(at, -1, `${file} holds ${prefix}`);
	const m = /\/\^\((.*)\)\//.exec(text.slice(at));
	assert.ok(m, `${file}: no /^(…)/ after ${prefix}`);
	return m[1].split('|');
}

describe('directive list', () => {
	const awkList = alternation(AWK_FILE, 'function cf_directive(text)');
	it('the awk holds the closed list', () => {
		assert.equal(awkList.length, 22);
	});
	it('the rule holds the same list, in the same order', () => {
		assert.deepEqual(alternation(RULE_FILE, 'const DIRECTIVE ='), awkList);
	});
	for (const major of MAJORS) {
		it(`${major.name}: the rule takes every directive of the awk's list`, { skip: major.skip }, () => {
			const cwd = HERE;
			for (const d of awkList) {
				const code = `// ${d}name\nconst a = 1;`;
				assert.deepEqual(ruleLines(major.api, cwd, 'a.js', code, []), [], d);
			}
		});
	}
});

// ── Parity with the awk ──────────────────────────────────────────────────────────────────────

const FIXTURE = {
	'src/forms.js': `#!/usr/bin/env node
// why: a reason alone
const a = 1; // why: a reason last on its line
/* why: a block reason */
const b = 2; /* why: a trailing block reason */
//why: no space before it
// eslint-disable-next-line no-console -- the report goes to stdout
console.log(a, b);
/* eslint-disable no-alert */
// @ts-expect-error the fixture has no types
const c = a + b;
/// <reference types="node" />
// prettier-ignore
const d = [1,2];
/* istanbul ignore next */
function e() { return c + d; }
export { e };
`,
	'src/refused.js': `// Retries three times.
const a = 1;
//  why: two spaces
const b = 2;
// Why: upper case
const c = 3;
// why:
const d = 4; // the gateway is slow
/* why: before code */ const f = 5;
// eslint-disable
const g = 6;
// eslint-disable-next-line -- no rule named
const h = 7;
// tslint:disable
const i = 8;
// see @ts-ignore in the docs
export { a, b, c, d, f, g, h, i };
`,
	'src/blocks.js': `// why: one
// why: two
const a = 1;
/* first
   second */
// after the block
const b = 2;
/* a */
// joins the line above
const c = 3;
// why: above
// eslint-disable-next-line no-console
// why: below
console.log(a, b, c);
/* opens
   closes */ // why: after the close
const d = 4; /* opens on code
  closes */
export { d };
`,
	'src/noise.js': `#!/usr/bin/env node
// ----------
const a = 1;
//
const b = 2;
/* ====== */
export { a, b };
`,
	'src/view.jsx': `export const View = () => (
	<div>
		{/* why: the list is empty on load */}
		{/* the list */}
	</div>
);
`,
	'lib/index.js': `/** Parses a duration into milliseconds. */
export function parse() { return 1; }
/** Not above an export. */
const x = 2;
/** Blank line below. */

export const y = x;
export const z = 3; /** Trailing doc. */
/**
 * Multi-line doc.
 */
export const w = 4;
/** Above a directive. */
// eslint-disable-next-line no-unused-vars
export const v = 5;
export default parse;
`,
	'lib/deep/inner.js': `/** Parses a duration into milliseconds. */
export function parse() { return 1; }
`,
	'src/plain.js': `/** Parses a duration into milliseconds. */
export function parse() { return 1; }
`,
	'entry.js': `/** Parses a duration into milliseconds. */
export function parse() { return 1; }
`,
	'src/closed.js': `/* eslint-disable-next-line */ code();
const a = 1;
/* eslint-disable-next-line -- the report */ code();
const b = 2;
/* eslint-disable-next-line no-console -- the report */ console.log(a);
console.log(b);
export { a, b };
`,
	'src/closed.jsx': `export const View = () => (
	<div>
		{/* eslint-disable-next-line */} <span />
		{/* eslint-disable-next-line no-console */} <span />
	</div>
);
`,
	'src/mid-line.js': `f(/* force */ true);
f(/* x */ a); // prose
const a = 1; /* why: a */ // why: b
const b = 1; /* x */ // why: b
const c = 1; /* x */ /* why: y */
export { a, b, c };
`,
	'src/mid-line.jsx': `export const V = () => <div>{/* why: x */}</div>;
`,
};

// A directive's text ends at its comment's close. ESLint applies a disable of every rule to the
// rule's own report, so these files are linted with inline config off.
const CLOSED = {
	'closed/disable.js': { code: '/* eslint-disable */ code();\nconst a = 1;\n', lines: [1] },
	'closed/disable-line.js': { code: '/* eslint-disable-line */ code();\n', lines: [1] },
	'closed/disable-comment.js': { code: '/* eslint-disable */ // x\n', lines: [1, 1] },
	'closed/disable-line-then-note.js': { code: '/* eslint-disable-line no-x */ /* note */ code();\n', lines: [1] },
	'closed/disable-reason.js': { code: '/* eslint-disable -- the report */ code();\n', lines: [1] },
	'closed/disable-rule.js': { code: '/* eslint-disable no-alert */ code();\n', lines: [] },
	'closed/mid-line-jsx-disable.jsx': { code: 'export const V = () => <div>{ /* eslint-disable */ }{x}</div>;\n', lines: [1] },
};
const INLINE_OFF = { linterOptions: { noInlineConfig: true } };

// Where ESLint and the awk cannot see the same comment: the first lines each one names.
const GAPS = {
	// A regex literal holding // or /* reads as a comment to the awk; an unclosed /* runs to the end.
	'gaps/regex-slashes.js': { code: 'const p = s.split(/\\//);\n', awk: [1], rule: [] },
	'gaps/regex-open-block.js': { code: 'const p = s.replace(/\\/*$/, "");\nconst b = 1;\n// why: x\nconst c = 2;\n', awk: [1], rule: [] },
	'gaps/regex-star.js': { code: 'const r = /a\\/*b/;\n// why: after\nexport { r };\n', awk: [1], rule: [] },
	// The line that closes a multi-line template literal hides its trailing comment from the awk.
	'gaps/template-close.js': { code: 'const t = `a\n${b}`; // prose\n', awk: [], rule: [2] },
	'gaps/template-close-plus.js': { code: 'const t = `a\n` + 1; // prose\n', awk: [], rule: [2] },
	// A string continued by a backslash at the line's end: its next line is a comment to the awk.
	'gaps/string-continued.js': { code: 'const s = "a \\\n// not a comment";\n', awk: [2], rule: [] },
	// ESLint types the shebang line as Shebang, which the rule skips; the awk sees its //.
	'gaps/shebang.js': { code: '#!/usr/bin/env -S node --no-warnings // x\n', awk: [1], rule: [] },
	// A quote the awk cannot pair hides the comment after it.
	'gaps/regex-quote.js': { code: "const r = /'/; // a quote in a regex\n", awk: [], rule: [1] },
	// A line inside a template literal is a comment to the awk.
	'gaps/template.js': { code: 'const t = `\n// inside a template\n`;\nexport { t };\n', awk: [2], rule: [] },
	// ESLint applies a bare disable to the rule's own report on that comment.
	'gaps/disable-line.js': { code: 'f(); // eslint-disable-line\n', awk: [1], rule: [] },
	'gaps/disable-block.js': { code: 'const a = 1;\n/* eslint-disable */\n// after it\n', awk: [2, 3], rule: [] },
};

const made = { files: [], folders: [] };
const root = mkdtempSync(join(tmpdir(), 'agentic-comments-'));
made.folders.push(root);
function put(path, text) {
	const parts = path.split('/');
	for (let i = 1; i < parts.length; i++) {
		const folder = join(root, ...parts.slice(0, i));
		if (!made.folders.includes(folder)) {
			mkdirSync(folder);
			made.folders.push(folder);
		}
	}
	writeFileSync(join(root, path), text);
	made.files.push(join(root, path));
}
for (const [path, text] of Object.entries(FIXTURE)) put(path, text);
for (const [path, gap] of Object.entries(GAPS)) put(path, gap.code);
for (const [path, closed] of Object.entries(CLOSED)) put(path, closed.code);
after(() => {
	for (const f of made.files) unlinkSync(f);
	for (const d of made.folders.reverse()) rmdirSync(d);
});

function awkLines(paths, globs) {
	const out = execFileSync('awk', ['-v', 'CF_MAIN=list', '-v', 'CF_AG=1', '-f', AWK_FILE], {
		cwd: root,
		input: `${paths.join('\n')}\n`,
		env: { ...process.env, CF_GLOBS: JSON.stringify(globs) },
	}).toString();
	const lines = Object.fromEntries(paths.map((p) => [p, []]));
	for (const row of out.split('\n').filter(Boolean)) {
		const m = /^(.*):(\d+)\t[a-z-]+$/.exec(row);
		assert.ok(m && m[1] in lines, `awk row: ${row}`);
		lines[m[1]].push(Number(m[2]));
	}
	return lines;
}

const PARITY_GLOBS = [['lib/*.js'], ['lib/**/*.js'], ['**/entry.js'], ['lib/**'], ['en**/try.js', 'li**/inner.js'], ['***/entry.js', 'lib/***/inner.js']];

describe('parity with comment-forms.awk', () => {
	const paths = Object.keys(FIXTURE);
	for (const globs of PARITY_GLOBS) {
		const awk = awkLines(paths, globs);
		it(`the awk names a block in the fixture, globs ${JSON.stringify(globs)}`, () => {
			assert.ok(Object.values(awk).flat().length >= 10);
		});
		for (const major of MAJORS) {
			it(`${major.name}: the same first lines per file, globs ${JSON.stringify(globs)}`, { skip: major.skip }, () => {
				for (const path of paths) {
					assert.deepEqual(ruleLines(major.api, root, path, FIXTURE[path], globs), awk[path], path);
				}
			});
		}
	}
	const closedPaths = Object.keys(CLOSED);
	const awkClosed = awkLines(closedPaths, []);
	for (const path of closedPaths) {
		it(`${path}: the awk names ${JSON.stringify(CLOSED[path].lines)}`, () => {
			assert.deepEqual(awkClosed[path], CLOSED[path].lines);
		});
		for (const major of MAJORS) {
			it(`${path}: ${major.name}, the rule names ${JSON.stringify(CLOSED[path].lines)}`, { skip: major.skip }, () => {
				assert.deepEqual(ruleLines(major.api, root, path, CLOSED[path].code, [], INLINE_OFF), CLOSED[path].lines);
			});
		}
	}
	const gapPaths = Object.keys(GAPS);
	const awkGaps = awkLines(gapPaths, []);
	for (const path of gapPaths) {
		it(`known gap ${path}: the awk names ${JSON.stringify(GAPS[path].awk)}`, () => {
			assert.deepEqual(awkGaps[path], GAPS[path].awk);
		});
		for (const major of MAJORS) {
			it(`known gap ${path}: ${major.name}, the rule names ${JSON.stringify(GAPS[path].rule)}`, { skip: major.skip }, () => {
				assert.deepEqual(ruleLines(major.api, root, path, GAPS[path].code, [], GAPS[path].extra), GAPS[path].rule);
			});
		}
	}
});

// ── The rule file under its own judgement ────────────────────────────────────────────────────

// A project in agentic mode copies the rule file in, so its own lint and the hook judge it too.
describe('the rule file fits the agentic forms', () => {
	const text = readFileSync(RULE_FILE, 'utf8');
	for (const major of MAJORS) {
		it(`${major.name}: the rule with no option reports nothing in it`, { skip: major.skip }, () => {
			const linter = new major.api.Linter({ cwd: HERE });
			const cfg = [{ files: ['**/*.mjs'], plugins: { local: plugin }, rules: { [RULE_ID]: 'error' }, languageOptions: LANGUAGE }];
			assert.deepEqual(linter.verify(text, cfg, RULE_FILE), []);
		});
	}
	it("the awk's list entry names nothing in it", () => {
		assert.deepEqual(awkLines([RULE_FILE], []), { [RULE_FILE]: [] });
	});
});

// ── The copy install-rule.sh writes ──────────────────────────────────────────────────────────

const INSTALL = join(HERE, 'install-rule.sh');
const project = mkdtempSync(join(tmpdir(), 'install-rule-'));
const COPY = join(project, 'eslint', 'agentic-comments.mjs');
execFileSync('sh', [INSTALL, '--project-root', project]);
after(() => {
	unlinkSync(COPY);
	rmdirSync(dirname(COPY));
	rmdirSync(project);
});

// The SourceCode ESLint builds for a text, taken from inside a rule.
function sourceOf(api, text, filename) {
	let seen = null;
	const probe = { rules: { probe: { create: (context) => ((seen = context.sourceCode), {}) } } };
	const linter = new api.Linter({ cwd: dirname(filename) });
	const cfg = [{ files: ['**/*.mjs'], plugins: { probe }, rules: { 'probe/probe': 'error' }, languageOptions: LANGUAGE }];
	assert.deepEqual(linter.verify(text, cfg, filename), [], `${filename} parses`);
	return seen;
}
const tokens = (source) => source.ast.tokens.map((t) => `${t.type} ${t.value}`);

describe('the copy install-rule.sh writes', () => {
	const text = readFileSync(RULE_FILE, 'utf8');
	const copy = readFileSync(COPY, 'utf8');
	for (const major of MAJORS) {
		it(`${major.name}: the copy holds no comment and the rule file's tokens`, { skip: major.skip }, () => {
			const original = sourceOf(major.api, text, RULE_FILE);
			const written = sourceOf(major.api, copy, COPY);
			assert.ok(original.getAllComments().length > 0, 'the rule file holds comments');
			assert.deepEqual(written.getAllComments(), []);
			assert.deepEqual(tokens(written), tokens(original));
		});
		it(`${major.name}: the copy, loaded as the plugin, reports nothing in itself`, { skip: major.skip }, async () => {
			const loaded = (await import(pathToFileURL(COPY).href)).default;
			const linter = new major.api.Linter({ cwd: project });
			const cfg = [{ files: ['**/*.mjs'], plugins: { local: loaded }, rules: { [RULE_ID]: 'error' }, languageOptions: LANGUAGE }];
			assert.deepEqual(linter.verify(copy, cfg, COPY), []);
		});
	}
});

// ── The copy under the eslint command ────────────────────────────────────────────────────────

// A project loads the copy from a flat config file and runs the eslint command, not the Linter class.
const CLI_GLOBS = ['lib/**'];
put(
	'eslint.config.mjs',
	`import local from ${JSON.stringify(pathToFileURL(COPY).href)};
export default [
	{ files: ['**/*.js', '**/*.jsx'], plugins: { local }, rules: { ${JSON.stringify(RULE_ID)}: ['error', { publicEntries: ${JSON.stringify(CLI_GLOBS)} }] }, languageOptions: ${JSON.stringify(LANGUAGE)} },
	{ files: ['**/*.jsx'], languageOptions: ${JSON.stringify(JSX)} },
];
`,
);
const requireHere = createRequire(import.meta.url);
// The eslint bin turns on node's compile cache, which writes under TMPDIR: the run gets a folder of
// its own, which must stay empty, and the cache is turned off.
const cliTmp = mkdtempSync(join(tmpdir(), 'agentic-comments-cli-'));
after(() => rmdirSync(cliTmp));

function cliLines(name, paths) {
	const pkg = requireHere.resolve(`${name}/package.json`);
	const bin = join(dirname(pkg), JSON.parse(readFileSync(pkg, 'utf8')).bin.eslint);
	const env = { ...process.env, TMPDIR: cliTmp, NODE_DISABLE_COMPILE_CACHE: '1' };
	const run = spawnSync(process.execPath, [bin, '--format', 'json', '--config', join(root, 'eslint.config.mjs'), ...paths], { cwd: root, encoding: 'utf8', env });
	assert.ok(run.status === 0 || run.status === 1, `${name} exits 0 or 1, got ${run.status}: ${run.stderr}`);
	assert.deepEqual(readdirSync(cliTmp), [], `${name} leaves nothing in its temp folder`);
	const real = realpathSync(root);
	const lines = {};
	for (const result of JSON.parse(run.stdout)) {
		const path = relative(real, result.filePath);
		assert.deepEqual(result.messages.filter((m) => m.fatal), [], `${path} parses`);
		lines[path] = result.messages.filter((m) => m.ruleId === RULE_ID).map((m) => m.line);
	}
	return lines;
}

describe('the copy under the eslint command', () => {
	const paths = Object.keys(FIXTURE);
	for (const major of MAJORS) {
		it(`${major.name}: the command names the Linter's first lines per file`, { skip: major.skip }, () => {
			const cli = cliLines(major.name, paths);
			assert.deepEqual(Object.keys(cli).sort(), [...paths].sort());
			assert.ok(Object.values(cli).flat().length >= 10);
			for (const path of paths) {
				assert.deepEqual(cli[path], ruleLines(major.api, root, path, FIXTURE[path], CLI_GLOBS), path);
			}
		});
	}
});
