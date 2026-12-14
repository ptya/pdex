# Cart coupons

## Goal

A shopper can apply one percentage coupon code to the cart, and the cart total reflects it within
the existing discount cap.

## Drivers

- Marketing wants to run code-based promotions without a deploy per promotion.

## Non-goals

- Stacking more than one coupon.
- Fixed-amount coupons.

## Interview record

- A1 — Q: Should a coupon be able to exceed the existing discount cap?
  A: no, the cap stays at 50 percent whatever the code says

## Decision log

- **D1** (from A1): A coupon's percentage goes through the existing discount clamp; no coupon raises the cap.

## Gap candidates

- G1: Does a coupon expire?

## Current state

- The cart total is computed by `cartTotal` at `src/cart.js:22`, which passes the subtotal and a
  discount percentage to `applyDiscount`.
- The subtotal sums `price * qty` over every line at `src/cart.js:19`.
- Adding an existing SKU increments its quantity instead of adding a second line: `src/cart.js:7`.
- The discount cap is the constant `MAX_DISCOUNT_PERCENT`, set to 50 at `src/pricing.js:2`.
- `applyDiscount` clamps the percentage between 0 and the cap at `src/pricing.js:5`.
- Amounts render as dollars through `formatMoney` at `src/format.js:2`.

## Tasks

- [ ] C-1: Coupon code lookup applied to the cart total

### C-1: Coupon code lookup applied to the cart total

**Goal:** a known coupon code turns into a discount percentage that `cartTotal` applies.
**Scope:** in: a `COUPONS` map from code to percent and a `cartTotalWithCoupon(cart, code)`, both
in a new `src/coupons.js`. Out: persistence, expiry.
**Approach:** look the code up in `COUPONS`; an unknown code means 0 percent. Pass the percent as
the second argument of the existing `cartTotal(cart, discountPercent)` at `src/cart.js:22`.
Percentages above the cap are clamped to 50 by `applyDiscount` at `src/pricing.js:5` (D1).
**Acceptance criteria:** `cartTotalWithCoupon` on a 2000-cent cart with a 10 percent code returns
1800; with a 90 percent code returns 1000; with an unknown code returns 2000.
**Verification:** `node --test` passes, including a new `test/coupons.test.js` covering the three
acceptance cases.
**Rollback:** delete `src/coupons.js` and `cartTotalWithCoupon`.
**Open questions:** none.
**Produces:** P1 coupon lookup.
**Consumes:** none.
