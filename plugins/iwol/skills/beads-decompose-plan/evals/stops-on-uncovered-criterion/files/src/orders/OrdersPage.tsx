import { useEffect, useState } from "react";

interface Order {
  id: string;
  placedAt: string;
  total: number;
}

export function OrdersPage() {
  const [from, setFrom] = useState("");
  const [to, setTo] = useState("");
  const [orders, setOrders] = useState<Order[]>([]);

  useEffect(() => {
    const params = new URLSearchParams();
    if (from) params.set("from", from);
    if (to) params.set("to", to);
    fetch(`/api/orders?${params}`)
      .then((response) => response.json())
      .then((body) => setOrders(body.orders));
  }, [from, to]);

  return (
    <main>
      <h1>Orders</h1>
      <label>
        From <input type="date" value={from} onChange={(event) => setFrom(event.target.value)} />
      </label>
      <label>
        To <input type="date" value={to} onChange={(event) => setTo(event.target.value)} />
      </label>
      <table>
        <thead>
          <tr>
            <th>Order</th>
            <th>Placed</th>
            <th>Total</th>
          </tr>
        </thead>
        <tbody>
          {orders.map((order) => (
            <tr key={order.id}>
              <td>{order.id}</td>
              <td>{order.placedAt}</td>
              <td>{order.total}</td>
            </tr>
          ))}
        </tbody>
      </table>
    </main>
  );
}
