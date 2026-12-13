import { describe, expect, it, vi } from "vitest";
import { getProject } from "./projects";

describe("getProject", () => {
  it("returns a 404 for a project the signed-in user doesn't own", async () => {
    const db = { query: vi.fn().mockResolvedValue([]), transaction: vi.fn() };
    const req = { user: { id: "u1" }, params: { id: "p1" } };
    const res = { status: vi.fn().mockReturnThis(), json: vi.fn() };
    await getProject(req as never, res as never, db);
    expect(res.status).toHaveBeenCalledWith(404);
  });
});
