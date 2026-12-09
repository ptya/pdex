// Limits `x` to the range from `lo` to `hi`, both included.
export function clamp(x, lo, hi) {
	if (x < lo) return lo;
	if (x > hi) return lo;
	return x;
}
