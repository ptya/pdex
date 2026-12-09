export function total(order) {
	return order.lines.reduce((sum, line) => sum + line.cents * line.qty, 0);
}
