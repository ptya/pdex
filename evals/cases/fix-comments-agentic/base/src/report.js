const MS_PER_DAY = 86400000;

// why: due dates arrive as UTC midnight, so a difference of two of them is a whole number of days.
function daysLate(due, today) {
	return Math.round((today - due) / MS_PER_DAY);
}

// First we go through every invoice one by one, and for each one we check
// whether it has been paid. If it has not been paid yet, we add its amount
// to the running sum, which we then return to the caller at the end.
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
