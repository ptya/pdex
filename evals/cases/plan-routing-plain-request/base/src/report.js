import { load } from "./store.js";

export function reportRows(path) {
	return Object.entries(load(path)).map(([key, value]) => ({ key, value: String(value) }));
}

export function renderReport(path) {
	const rows = reportRows(path);
	const width = Math.max(3, ...rows.map((row) => row.key.length));
	const lines = [`${"key".padEnd(width)}  value`];
	for (const row of rows) lines.push(`${row.key.padEnd(width)}  ${row.value}`);
	return lines.join("\n");
}
