import { formatAmount } from './money.js';
import { sumLines } from './lines.js';

export function invoiceTotal(invoice) {
	return formatAmount(sumLines(invoice.lines));
}
