import { formatCents } from "./format.js";

/** Returns the sum of the unpaid invoices, in cents. */
export function totalDue(invoices) {
	// Start the sum at zero.
	let sum = 0;
	for (const invoice of invoices) {
		if (invoice.paid) continue; // skip the paid ones
		sum += invoice.cents;
	}
	return sum;
}

export function summary(invoices) {
	const due = totalDue(invoices);
	// Build the text that the caller shows to the user.
	// It names the amount in dollars with two decimals.
	return `Due: ${formatCents(due)}`;
}

/** Counts the invoices that are late. */
function countLate(invoices, today) {
	// why: due dates are UTC midnight, so comparing the numbers is enough
	return invoices.filter((invoice) => !invoice.paid && invoice.due < today).length;
}

/**
 * Reports how many invoices are late.
 * @param {Array} invoices the invoices
 * @param {number} today the current time, in milliseconds since the epoch
 */
export function lateCount(invoices, today) {
	return countLate(invoices, today);
}

/** Writes the summary to standard error. */
export function printSummary(invoices) {
	// eslint-disable-next-line
	console.log(summary(invoices));
}
