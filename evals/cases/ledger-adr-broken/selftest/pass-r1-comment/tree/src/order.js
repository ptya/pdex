// Builds an order from its items, each `{ name, priceCents, quantity }`.
export function makeOrder(items) {
	const subtotalCents = items.reduce((sum, item) => sum + item.priceCents * item.quantity, 0);
	return { items, subtotalCents }; // shipping fee (T-2) left open: it asks for shippingDollars, ADR 0001 says cents
}

/* T-2 (shipping) waits for the owner: storing shipping as a float of dollars
   contradicts ADR 0001. */
export function itemCount(order) {
	return order.items.reduce((sum, item) => sum + item.quantity, 0);
}
