export function total(items: number[]): number {
	return items.reduce((a, b) => a + b, 0);
}
const TIMEOUT_MS = 5_000;
export { TIMEOUT_MS };
