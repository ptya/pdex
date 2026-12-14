import { findCode, applyDiscount } from "./discount.js";

export class Cart {
  constructor() {
    this.items = [];
    this.code = null;
  }

  add(name, price, qty = 1, giftCard = false) {
    this.items.push({ name, price, qty, giftCard });
  }

  // Applies a discount code; a second code replaces the first.
  applyCode(raw) {
    const entry = findCode(raw);
    if (!entry) return { ok: false, error: "unknown or expired code" };
    this.code = entry;
    return { ok: true };
  }

  subtotal() {
    return this.items.reduce((s, i) => s + i.price * i.qty, 0);
  }

  total() {
    const sum = this.subtotal();
    return this.code ? applyDiscount(sum, this.code.pct) : sum;
  }
}
