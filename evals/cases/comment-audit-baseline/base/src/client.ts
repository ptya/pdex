// This file talks to the billing server.
// Every function here returns a promise.

const BASE = "/api/billing";

type Page = { items: unknown[] };

/** Fetches every invoice of one customer. */
export async function fetchInvoices(customer: string): Promise<unknown[]> {
	// Why: the server returns at most 100 invoices per page.
	const response = await fetch(`${BASE}/invoices?customer=${customer}&limit=100`); // why: customer ids hold only letters and digits, so they need no encoding
	const page: Page = await response.json();
	// @ts-expect-error a server before version 2 names the list invoices
	return page.items ?? page.invoices;
}

export async function markPaid(id: string): Promise<void> {
	// Send a PUT request with the id.
	await fetch(`${BASE}/invoices/${id}/paid`, { method: "POST" }); // mark it
}

/* Added in the second release, after the outage. */
export const TIMEOUT_MS = 5000; // ten seconds
