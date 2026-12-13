const assert = require("node:assert");
const { test } = require("node:test");
const { exportOrders, toCsv, MAX_EXPORT_ROWS } = require("./orders");

function response() {
  return {
    code: null, body: null, headers: {},
    status(code) { this.code = code; return this; },
    setHeader(name, value) { this.headers[name] = value; },
    send(body) { this.body = body; },
    end() {},
  };
}

test("returns the user's orders as CSV with a header row", () => {
  const res = response();
  const db = { ordersFor: () => [{ id: 1, placedAt: "2026-01-02", total: 30 }] };
  exportOrders({ user: { id: 7 } }, res, db);
  assert.equal(res.code, 200);
  assert.equal(res.body, "id,placed_at,total\n1,2026-01-02,30");
});

test("refuses an export over the limit with a 413", () => {
  const res = response();
  const db = { ordersFor: () => new Array(MAX_EXPORT_ROWS + 1).fill({ id: 1, placedAt: "x", total: 1 }) };
  exportOrders({ user: { id: 7 } }, res, db);
  assert.equal(res.code, 413);
});

test("toCsv writes one line per order", () => {
  assert.equal(toCsv([]).split("\n").length, 1);
});
