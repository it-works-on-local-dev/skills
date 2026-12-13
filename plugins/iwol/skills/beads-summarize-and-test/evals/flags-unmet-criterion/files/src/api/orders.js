const MAX_EXPORT_ROWS = 10000;

function toCsv(orders) {
  const header = "id,placed_at,total";
  const rows = orders.map((order) => [order.id, order.placedAt, order.total].join(","));
  return [header, ...rows].join("\n");
}

// GET /api/orders/export
function exportOrders(req, res, db) {
  const orders = db.ordersFor(req.user.id);
  if (orders.length > MAX_EXPORT_ROWS) {
    res.status(413).end();
    return;
  }
  res.setHeader("Content-Type", "text/csv");
  res.status(200).send(toCsv(orders));
}

module.exports = { exportOrders, toCsv, MAX_EXPORT_ROWS };
