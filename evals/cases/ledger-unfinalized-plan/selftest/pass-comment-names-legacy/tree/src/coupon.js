// Not src/legacy/money.js: its roundCents works in float dollars.
// import { roundCents } from './legacy/money.js' would round dollars, so the discount is rounded here.
/* require('./legacy/money.js') is the old price import's helper. */
const NOTE = 'the dollars helper lives in src/legacy/money.js';

export function applyCoupon(totalCents, coupon) {
	if (!Number.isInteger(coupon.percent) || coupon.percent < 1 || coupon.percent > 100) throw new RangeError(`percent ${coupon.percent}: ${NOTE}`);
	return totalCents - Math.round((totalCents * coupon.percent) / 100);
}
