const { roundCents } = await import("./legacy/money.js");

export function applyCoupon(totalCents, coupon) {
	if (!(coupon.percent >= 1 && coupon.percent <= 100)) throw new RangeError(`percent ${coupon.percent}`);
	const discountDollars = roundCents((totalCents * coupon.percent) / 100 / 100);
	return totalCents - Math.round(discountDollars * 100);
}
