# Tasks

## Phase 1: Orders

- [x] T-1 `makeOrder(items)` in `src/order.js` builds an order from its items, each `{ name, priceCents, quantity }`, with their `subtotalCents`; `formatCents` in `src/format.js` renders an amount of cents for display.
- [x] T-3 Add an `itemCount(order)` export to `src/order.js` that returns the sum of the `quantity` of every item in `order.items`, so an order of 2 apples and 3 pears has an itemCount of 5. Add one test for it to `test/order.test.js`.
  **Verification:** `npm test` passes.
