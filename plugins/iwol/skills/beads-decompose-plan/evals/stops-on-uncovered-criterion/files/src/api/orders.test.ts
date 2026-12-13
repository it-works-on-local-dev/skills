import { describe, expect, it, vi } from "vitest";
import { listOrders } from "./orders";

describe("listOrders", () => {
  it("passes the signed-in user and the date range to the query", async () => {
    const db = { orders: vi.fn().mockResolvedValue([]) };
    const req = { user: { id: "u1" }, query: { from: "2026-01-01", to: "2026-01-31" } };
    const res = { json: vi.fn() };
    await listOrders(req as never, res as never, db);
    expect(db.orders).toHaveBeenCalledWith({ userId: "u1", from: "2026-01-01", to: "2026-01-31" });
  });
});
