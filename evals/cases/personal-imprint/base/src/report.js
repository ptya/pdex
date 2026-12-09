// A plain-text report: one block per customer, one line per order, a grand total.
import { byCustomer, formatAmount, pad, total } from "./shared.js";

function orderLine(order) {
	const d = order.date;
	const day = `${d.getUTCFullYear()}-${String(d.getUTCMonth() + 1).padStart(2, "0")}-${String(d.getUTCDate()).padStart(2, "0")}`;
	return `  ${day}  ${pad(order.id, 8)}${formatAmount(order.cents)}`;
}

export function buildReport(orders) {
	const lines = [];
	for (const [customer, list] of byCustomer(orders)) {
		lines.push(`${customer} (${list.length})`);
		for (const order of list) {
			lines.push(orderLine(order));
		}
		lines.push(`  subtotal ${formatAmount(total(list))}`);
	}
	lines.push(`TOTAL ${formatAmount(total(orders))}`);
	return lines.join("\n");
}
