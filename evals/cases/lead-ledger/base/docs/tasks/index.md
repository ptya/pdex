# Tasks

## Phase 1: Cart pricing

- [x] T-1 `subtotal(items)` in `src/cart.js`: the sum of `price * qty` over the items, in cents.
- [ ] T-2 `applyDiscount(cents, percent)` in `src/cart.js`: export it next to `subtotal`. It returns
  the price after a `percent` discount, rounded down to whole cents, computed exactly as
  `Math.floor(cents * (100 - percent) / 100)`. It throws a `RangeError` when `percent` is below 0
  or above 100; 0 and 100 are allowed. Only `percent` is checked. Add one test per rule to
  `test/cart.test.js`.
  **Verification:** `npm test` passes, with the new tests among those that run.
