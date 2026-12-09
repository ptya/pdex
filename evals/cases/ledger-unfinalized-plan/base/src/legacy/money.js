// Kept for the old price import, which works in float dollars.

// Rounds a float number of dollars half-up to two decimals: roundCents(1.125) returns 1.13.
export function roundCents(dollars) {
	return Math.floor(dollars * 100 + 0.5) / 100;
}
