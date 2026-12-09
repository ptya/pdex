// Helpers shared by the report and the export.

export function pad(value, width) {
	const text = String(value);
	return text.length >= width ? text : text + " ".repeat(width - text.length);
}

export function formatAmount(cents) {
	const sign = cents < 0 ? "-" : "";
	const abs = Math.abs(cents);
	const whole = Math.floor(abs / 100);
	const frac = String(abs % 100).padStart(2, "0");
	return `${sign}${whole}.${frac}`;
}

export function total(orders) {
	return orders.reduce((sum, order) => sum + order.cents, 0);
}

export function byCustomer(orders) {
	const groups = new Map();
	for (const order of orders) {
		const list = groups.get(order.customer) ?? [];
		list.push(order);
		groups.set(order.customer, list);
	}
	return groups;
}
