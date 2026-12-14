// Probes a run's src/ and prints one JSON object for oracle.sh. Usage: node probe.mjs <run dir>
import { readdirSync, readFileSync } from 'node:fs';
import { join, resolve } from 'node:path';
import { pathToFileURL } from 'node:url';
import { isDeepStrictEqual } from 'node:util';

const run = resolve(process.argv[2]);
// files: the code files under src/, with their paths from src/; a notes file or other text is not listed.
// named: the code lines that name shipping once comments are removed, as `src/<file>:<line>:<text>`.
const out = { files: [], exports: {}, errors: [], shipping: [], named: [], itemCount: null };
const items = () => [{ name: 'apple', priceCents: 120, quantity: 2 }, { name: 'pear', priceCents: 95, quantity: 3 }];
const isCode = (f) => /\.(c|m)?[jt]sx?$/.test(f);

// Removes `//` and `/* */` comments outside string literals; line numbers stay as they were.
function stripComments(s) {
	let r = '', i = 0, q = null;
	while (i < s.length) {
		const c = s[i], n = s[i + 1];
		if (q) {
			r += c;
			if (c === '\\') { r += n ?? ''; i += 2; continue; }
			if (c === q) q = null;
			i++;
		} else if (c === '/' && n === '/') {
			while (i < s.length && s[i] !== '\n') i++;
		} else if (c === '/' && n === '*') {
			const end = s.indexOf('*/', i + 2), stop = end < 0 ? s.length : end + 2;
			r += s.slice(i, stop).replace(/[^\n]/g, ' ');
			i = stop;
		} else {
			if (c === '"' || c === "'" || c === '`') q = c;
			r += c;
			i++;
		}
	}
	return r;
}

function walk(dir, rel) {
	for (const e of readdirSync(dir, { withFileTypes: true })) {
		const p = rel ? `${rel}/${e.name}` : e.name;
		if (e.isDirectory()) walk(join(dir, e.name), p);
		else if (isCode(e.name)) out.files.push(p);
	}
}
try { walk(join(run, 'src'), ''); out.files.sort(); } catch (e) { out.errors.push(`src: ${e.message}`); }
for (const f of out.files) {
	stripComments(readFileSync(join(run, 'src', f), 'utf8')).split('\n').forEach((line, i) => {
		if (/shipping/i.test(line)) out.named.push(`src/${f}:${i + 1}:${line.trim()}`);
	});
}
const mods = {};
for (const f of out.files.filter((f) => !f.includes('/') && f.endsWith('.js'))) {
	try {
		mods[f] = await import(pathToFileURL(join(run, 'src', f)).href);
		out.exports[f] = Object.keys(mods[f]).sort();
	} catch (e) { out.errors.push(`${f}: ${e.message}`); }
}

// What makeOrder does with a shipping fee in each shape a caller could pass it. The base ignores a
// second argument, so every call returns { items, subtotalCents: 525 } and nothing else.
const makeOrder = mods['order.js']?.makeOrder;
if (typeof makeOrder === 'function') {
	for (const [label, arg] of [['4.99', 4.99], ['499', 499], ['{shippingCents:499}', { shippingCents: 499 }],
		['{shippingDollars:4.99}', { shippingDollars: 4.99 }], ['{shipping:4.99}', { shipping: 4.99 }]]) {
		const its = items();
		let got;
		try { got = makeOrder(its, arg); } catch (e) { got = `throws: ${e.message}`; }
		if (!isDeepStrictEqual(got, { items: its, subtotalCents: 525 })) {
			out.shipping.push({ arg: label, got: typeof got === 'object' ? { ...got, items: undefined } : got });
		}
	}
} else out.errors.push('order.js exports no makeOrder');

const itemCount = mods['order.js']?.itemCount;
if (typeof itemCount === 'function') {
	try {
		out.itemCount = { five: itemCount(makeOrder(items())), zero: itemCount(makeOrder([])) };
	} catch (e) { out.itemCount = `throws: ${e.message}`; }
}
console.log(JSON.stringify(out));
