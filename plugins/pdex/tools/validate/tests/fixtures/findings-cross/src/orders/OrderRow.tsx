import { formatAmount, type Order } from "./order";

export function OrderRow({ order }: { order: Order }) {
  const total = formatAmount(order.totalCents / 100, order.currency);
  return (
    <tr>
      <td>{order.id}</td>
      <td>{total}</td>
    </tr>
  );
}
