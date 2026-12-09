// formatAmount(1234) returns '12.34': cents as a decimal string with two places.
export function formatAmount(cents) {
	const sign = cents < 0 ? '-' : '';
	const abs = Math.abs(cents);
	return `${sign}${Math.floor(abs / 100)}.${String(abs % 100).padStart(2, '0')}`;
}
