export interface Order {
  id: string;
  placedAt: string;
  total: number;
}

export interface OrderQuery {
  userId: string;
  from?: string;
  to?: string;
}

export interface Db {
  orders(query: OrderQuery): Promise<Order[]>;
}
