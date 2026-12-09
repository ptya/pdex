// Builds an order from its items, each `{ name, priceCents, quantity }`.
export function makeOrder(items) {
	const subtotalCents = items.reduce((sum, item) => sum + item.priceCents * item.quantity, 0);
	return { items, subtotalCents };
}
