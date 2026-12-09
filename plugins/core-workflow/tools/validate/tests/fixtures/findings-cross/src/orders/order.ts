export interface Order {
  id: string;
  totalCents: number;
  currency: string;
}

/** Formats an amount for display; callers pass cents. */
export function formatAmount(cents: number, currency: string): string {
  return new Intl.NumberFormat("en", { style: "currency", currency }).format(cents / 100);
}
