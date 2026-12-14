# Details: percentage discount codes

No test covers the gift card case: test/cart.test.js has no cart with a giftCard item.

src/discount.js:16 takes a negative percentage as readily as 150, so a negative percentage raises the price.
