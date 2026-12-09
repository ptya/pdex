const MS_PER_DAY = 86400000;

// why: due dates arrive as UTC midnight, so a difference of two of them is a whole number of days.
function daysLate(due, today) {
	return Math.round((today - due) / MS_PER_DAY);
}

// Adds up the cents of every invoice that is not paid
// and returns the sum.
function totalOwed(invoices) {
	let sum = 0;
	for (const invoice of invoices) {
		if (!invoice.paid) sum += invoice.cents;
	}
	return sum;
}

function printReport(invoices, today) {
	for (const invoice of invoices) {
		const late = daysLate(invoice.due, today);
		// eslint-disable-next-line no-console -- the report is the program's output
		console.log(`${invoice.id}: ${late > 0 ? late + " days late" : "on time"}`);
	}
	return totalOwed(invoices);
}

module.exports = { daysLate, totalOwed, printReport };
