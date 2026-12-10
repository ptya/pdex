import { formatAmount, type Order } from "./order";

export function OrderSummary({ orders }: { orders: Order[] }) {
  const cents = orders.reduce((sum, i) => sum + i.totalCents, 0);
  const currency = orders[0]?.currency ?? "EUR";
  return <p>Total: {formatAmount(cents, currency)}</p>;
}
