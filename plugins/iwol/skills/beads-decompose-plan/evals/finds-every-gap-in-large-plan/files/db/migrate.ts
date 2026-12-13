import { readdirSync, readFileSync } from "node:fs";
import { join } from "node:path";
import type { Db } from "../src/api/db";

// Applies the SQL files in db/migrations in name order. With `upTo`, stops after that file.
export async function migrate(db: Db, upTo?: string) {
  const dir = join(__dirname, "migrations");
  for (const file of readdirSync(dir).filter((name) => name.endsWith(".sql")).sort()) {
    for (const statement of readFileSync(join(dir, file), "utf8").split(";")) {
      if (statement.trim()) await db.query(statement);
    }
    if (file === upTo) break;
  }
}
