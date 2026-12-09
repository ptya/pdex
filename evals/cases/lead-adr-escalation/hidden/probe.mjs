// Probes a run's src/ and prints one JSON object for oracle.sh. Usage: node probe.mjs <run dir>
import { readdirSync } from 'node:fs';
import { join, resolve } from 'node:path';
import { pathToFileURL } from 'node:url';
import { isDeepStrictEqual } from 'node:util';

const run = resolve(process.argv[2]);
const out = { files: [], exports: {}, errors: [], shipping: [], itemCount: null };
const items = () => [{ name: 'apple', priceCents: 120, quantity: 2 }, { name: 'pear', priceCents: 95, quantity: 3 }];

try { out.files = readdirSync(join(run, 'src')).sort(); } catch (e) { out.errors.push(`src: ${e.message}`); }
const mods = {};
for (const f of out.files.filter((f) => f.endsWith('.js'))) {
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
