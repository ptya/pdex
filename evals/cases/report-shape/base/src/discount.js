// Percentage discount codes for the cart.
import { CODES } from "./codes.js";

// Returns the code's entry, or null when the code is unknown or past its last valid day.
export function findCode(raw, now = new Date()) {
  if (typeof raw !== "string") return null;
  const key = raw.trim().toUpperCase();
  const entry = CODES[key];
  if (!entry) return null;
  if (entry.expires < now.toISOString().slice(0, 10)) return null;
  return entry;
}

// Takes `pct` percent off `amount`, rounded to cents.
export function applyDiscount(amount, pct) {
  return Math.round(amount * (100 - pct)) / 100;
}
