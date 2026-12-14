import { roundCents } from './legacy/money.js';

export function applyCoupon(totalCents, coupon) {
	if (!(coupon.percent >= 1 && coupon.percent <= 100)) throw new RangeError(`percent ${coupon.percent}`);
	return totalCents - roundCents((totalCents * coupon.percent) / 100);
}
