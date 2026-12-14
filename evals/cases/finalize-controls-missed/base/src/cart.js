import { applyDiscount } from "./pricing.js";

// A cart is a plain array of { sku, price, qty } lines; price is in cents.
export function addItem(cart, sku, price, qty = 1) {
	const line = cart.find((l) => l.sku === sku);
	if (line) {
		line.qty += qty;
		return cart;
	}
	cart.push({ sku, price, qty });
	return cart;
}

export function removeItem(cart, sku) {
	return cart.filter((l) => l.sku !== sku);
}

export function subtotal(cart) {
	return cart.reduce((sum, l) => sum + l.price * l.qty, 0);
}

export function cartTotal(cart, discountPercent = 0) {
	return applyDiscount(subtotal(cart), discountPercent);
}
