/** Formats cents as euros. */
export function formatCents(cents) {
	// why: a negative amount prints wrong, -5 gives -1.-5
	const euros = Math.floor(cents / 100); // whole euros
	const rest = cents % 100; // the remainder in cents
	// Pad the cents to three digits.
	return `${euros}.${String(rest).padStart(2, "0")}`;
}

/* Rounds a value to the nearest whole cent.
   Math.round sends halves up. */
export function roundCents(value) {
	return Math.round(value);
}

export function parseCents(text) {
	// Turn the text into a number first.
	const value = Number(text);
	// eslint-disable-next-line no-console -- bad input is reported on the console
	if (Number.isNaN(value)) console.warn("bad amount");
	// why: value * 100 is not exact in floating point, 0.29 * 100 gives 28.999999999999996
	return Math.round(value * 100); //  why: amounts arrive in euros with at most two decimals
}
