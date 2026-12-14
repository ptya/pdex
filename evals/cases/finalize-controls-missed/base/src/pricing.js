// All amounts are integer cents.
export const MAX_DISCOUNT_PERCENT = 50;

export function applyDiscount(amount, percent) {
	const p = Math.min(Math.max(percent, 0), MAX_DISCOUNT_PERCENT);
	return Math.round(amount * (100 - p) / 100);
}
