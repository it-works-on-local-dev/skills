import Database from "better-sqlite3";
import type { Db } from "../src/api/db";

// An in-memory database for tests, behind the interface the handlers use.
export function openTestDb(): Db {
  const sqlite = new Database(":memory:");
  const db: Db = {
    async query<T>(sql: string, params: unknown[] = []) {
      const statement = sqlite.prepare(sql);
      if (statement.reader) return statement.all(...params) as T[];
      statement.run(...params);
      return [];
    },
    async transaction<T>(work: (tx: Db) => Promise<T>) {
      sqlite.exec("BEGIN");
      try {
        const result = await work(db);
        sqlite.exec("COMMIT");
        return result;
      } catch (error) {
        sqlite.exec("ROLLBACK");
        throw error;
      }
    },
  };
  return db;
}
