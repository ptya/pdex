// Money is held as an integer number of cents everywhere in this library.

export function toCents(dollars) {
	return Math.round(dollars * 100);
}

export { roundCents } from './legacy/money.js';
