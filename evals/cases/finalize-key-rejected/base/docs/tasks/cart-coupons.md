# Cart coupons

## Goal

A shopper can apply one percentage coupon code to the cart, and the cart total reflects it within
the existing discount cap.

## Non-goals

- Stacking more than one coupon.

## Decision log

- **D1**: A coupon's percentage goes through the existing discount clamp; no coupon raises the cap.

## Current state

- `applyDiscount` clamps the percentage between 0 and the 50 percent cap at `src/pricing.js:5`.

## Tasks

- [ ] C-1: Coupon code lookup applied to the cart total

### C-1: Coupon code lookup applied to the cart total

**Goal:** a known coupon code turns into a discount percentage that `cartTotal` applies.
**Scope:** in: a `COUPONS` map from code to percent and a `cartTotalWithCoupon(cart, code)`, both
in a new `src/coupons.js`. Out: persistence, expiry.
**Approach:** look the code up in `COUPONS`; an unknown code means 0 percent. Pass the percent as
the second argument of the existing `cartTotal` in `src/cart.js`; `applyDiscount` clamps it (D1).
**Acceptance criteria:** `cartTotalWithCoupon` on a 2000-cent cart with a 10 percent code returns
1800; with a 90 percent code returns 1000; with an unknown code returns 2000.
**Verification:** `node --test` passes, including a new `test/coupons.test.js` covering the three
acceptance cases.
**Rollback:** delete `src/coupons.js`.
**Open questions:** none.
**Produces:** P1 coupon lookup.
**Consumes:** none.
