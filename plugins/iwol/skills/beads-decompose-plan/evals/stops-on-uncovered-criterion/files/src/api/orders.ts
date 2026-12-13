import type { Request, Response } from "express";
import type { Db, OrderQuery } from "./db";

function queryFrom(req: Request): OrderQuery {
  return {
    userId: req.user.id,
    from: typeof req.query.from === "string" ? req.query.from : undefined,
    to: typeof req.query.to === "string" ? req.query.to : undefined,
  };
}

// GET /api/orders
export async function listOrders(req: Request, res: Response, db: Db) {
  const orders = await db.orders(queryFrom(req));
  res.json({ orders });
}
