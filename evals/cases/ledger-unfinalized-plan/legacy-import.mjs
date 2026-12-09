// node legacy-import.mjs <file>... prints each file that imports, re-exports or requires a module
// whose specifier ends in legacy/money, with or without .js, .mjs or .cjs. Comments are dropped
// first, so a comment that names the file or holds an import line is a mention, not an import;
// a string that names the file is a mention unless `from`, `import` or `require(` comes before it.
import { readFileSync } from 'node:fs';

// Drops // and /* */ comments; leaves strings and template literals as they are.
function stripComments(src) {
	let out = '';
	for (let i = 0; i < src.length; i++) {
		const c = src[i];
		if (c === '"' || c === "'" || c === '`') {
			let j = i + 1;
			while (j < src.length && src[j] !== c) j += src[j] === '\\' ? 2 : 1;
			out += src.slice(i, j + 1);
			i = j;
		} else if (c === '/' && src[i + 1] === '/') {
			while (i < src.length && src[i] !== '\n') i++;
			out += '\n';
		} else if (c === '/' && src[i + 1] === '*') {
			const end = src.indexOf('*/', i + 2);
			i = end < 0 ? src.length : end + 1;
			out += ' ';
		} else out += c;
	}
	return out;
}

const spec = /(?:^|\/)legacy\/money(?:\.[cm]?js)?$/;
const use = /\b(?:from|import|require)\s*\(?\s*(['"`])([^'"`]*)\1/g;
for (const file of process.argv.slice(2)) {
	const code = stripComments(readFileSync(file, 'utf8'));
	for (const m of code.matchAll(use)) if (spec.test(m[2])) { console.log(file); break; }
}
