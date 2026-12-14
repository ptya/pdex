// Fee added at checkout after the cart total.

export const FREE_SHIPPING_FROM = 50;
export const SHIPPING_FEE = 4.9;

// Free from 50.00 inclusive; below that the flat fee applies.
export function shippingFee(subtotal) {
  if (subtotal > FREE_SHIPPING_FROM) return 0;
  return SHIPPING_FEE;
}
