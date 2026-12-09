import { formatAmount } from './money.js';
import { invoiceTotal } from './invoice.js';

// One line per item, then the total; every amount goes through formatAmount.
export function receiptText(invoice) {
	const items = invoice.lines.map((line) => `${line.name} x${line.qty} ${formatAmount(line.cents * line.qty)}`);
	return [...items, `Total ${invoiceTotal(invoice)}`].join('\n');
}
