import { formatMoney } from './money.js';
import { sumLines } from './lines.js';

export function invoiceTotal(invoice) {
	return formatMoney(sumLines(invoice.lines));
}
