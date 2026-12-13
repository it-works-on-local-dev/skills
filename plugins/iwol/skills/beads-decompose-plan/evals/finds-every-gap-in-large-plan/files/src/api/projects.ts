import type { Request, Response } from "express";
import type { Db } from "./db";

interface Project {
  id: string;
  owner_id: string;
  name: string;
}

async function ownedProject(db: Db, id: string, userId: string) {
  const [project] = await db.query<Project>("SELECT * FROM projects WHERE id = ? AND owner_id = ?", [id, userId]);
  return project;
}

// GET /api/projects
export async function listProjects(req: Request, res: Response, db: Db) {
  const projects = await db.query<Project>("SELECT * FROM projects WHERE owner_id = ?", [req.user.id]);
  res.json({ projects });
}

// GET /api/projects/:id
export async function getProject(req: Request, res: Response, db: Db) {
  const project = await ownedProject(db, req.params.id, req.user.id);
  if (!project) {
    res.status(404).json({ message: "No such project." });
    return;
  }
  res.json({ project });
}

// DELETE /api/projects/:id
export async function deleteProject(req: Request, res: Response, db: Db) {
  const project = await ownedProject(db, req.params.id, req.user.id);
  if (!project) {
    res.status(404).json({ message: "No such project." });
    return;
  }
  await db.query("DELETE FROM projects WHERE id = ?", [project.id]);
  res.status(204).end();
}
