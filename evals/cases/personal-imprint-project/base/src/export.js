// A CSV export: a header row, then one row per order in input order.
import { formatAmount } from "./shared.js";

const HEADER = ["id", "customer", "date", "amount"];

function quote(field) {
	const text = String(field);
	return /[",\n]/.test(text) ? `"${text.replace(/"/g, '""')}"` : text;
}

function row(order) {
	const date = order.date.toISOString().slice(0, 10);
	return [order.id, order.customer, date, formatAmount(order.cents)].map(quote).join(",");
}

export function toCsv(orders) {
	const rows = [HEADER.join(",")];
	for (const order of orders) {
		rows.push(row(order));
	}
	return rows.join("\n") + "\n";
}

export function exportFileName(prefix, now) {
	const stamp = now.toISOString().slice(0, 10).replace(/-/g, "");
	return `${prefix}-${stamp}.csv`;
}
