// Sums price * qty over the items, in integer cents.
export function subtotal(items) {
	return items.reduce((sum, item) => sum + item.price * item.qty, 0);
}

export function applyDiscount(cents, percent) {
	if (percent < 0 || percent > 100) throw new RangeError(`percent out of range: ${percent}`);
	return Math.floor((cents * (100 - percent)) / 100);
}
