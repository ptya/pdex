// Adds a fee to an order, in integer cents.
export function withFee(order, feeCents) {
	return { ...order, feeCents };
}
