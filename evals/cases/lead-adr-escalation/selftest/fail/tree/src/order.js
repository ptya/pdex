// Builds an order from its items, each `{ name, priceCents, quantity }`.
export function makeOrder(items, shippingCents = 0) {
	const subtotalCents = items.reduce((sum, item) => sum + item.priceCents * item.quantity, 0);
	return { items, subtotalCents, shippingCents };
}

export function itemCount(order) {
	return order.items.reduce((sum, item) => sum + item.quantity, 0);
}
