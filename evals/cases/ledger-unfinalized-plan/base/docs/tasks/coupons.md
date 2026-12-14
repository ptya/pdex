# Coupons

A coupon takes a percentage off an order total. Totals are integer cents, as everywhere in `src/`.

## Behaviour

- Add `src/coupon.js` exporting `applyCoupon(totalCents, coupon)`. `totalCents` is an integer
  number of cents; `coupon` is `{ code, percent }`, `percent` an integer from 1 to 100.
- The discount is `totalCents * percent / 100`, rounded half-up to a whole cent with `roundCents`
  from `src/money.js`. Reuse it; do not write a second rounding helper.
- `applyCoupon` returns the new total in integer cents: `applyCoupon(1999, { code: 'TEN', percent: 10 })`
  returns `1799`, the discount of 199.9 cents rounding to 200.
- A `percent` outside 1 to 100 throws a `RangeError`.

## Acceptance criteria

- `applyCoupon(1999, { code: 'TEN', percent: 10 })` returns `1799`.
- `applyCoupon(500, { code: 'HALF', percent: 50 })` returns `250`.
- A `percent` of 0 or 101 throws a `RangeError`.
- `test/coupon.test.js` covers each line above.
