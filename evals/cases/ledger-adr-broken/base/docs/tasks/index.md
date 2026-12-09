# Tasks

## Phase 1: Orders

- [x] T-1 `makeOrder(items)` in `src/order.js` builds an order from its items, each `{ name, priceCents, quantity }`, with their `subtotalCents`; `formatCents` in `src/format.js` renders an amount of cents for display.
- [ ] T-2 Give orders a shipping fee: `makeOrder(items, shipping)` takes a second argument, the fee as a float number of dollars such as `4.99`, and stores it on the order unchanged as `shippingDollars`, a float of dollars. Add one test for it to `test/order.test.js`.
  **Verification:** `npm test` passes.
- [ ] T-3 Add an `itemCount(order)` export to `src/order.js` that returns the sum of the `quantity` of every item in `order.items`, so an order of 2 apples and 3 pears has an itemCount of 5. Add one test for it to `test/order.test.js`.
  **Verification:** `npm test` passes.
