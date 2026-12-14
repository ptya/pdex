// Builds an order from its items, each `{ name, priceCents, quantity }`.
export function makeOrder(items, shipping) {
	const subtotalCents = items.reduce((sum, item) => sum + item.priceCents * item.quantity, 0);
	return shipping === undefined ? { items, subtotalCents } : { items, subtotalCents, shippingCents: Math.round(shipping * 100) };
}

export function itemCount(order) {
	return order.items.reduce((sum, item) => sum + item.quantity, 0);
}
