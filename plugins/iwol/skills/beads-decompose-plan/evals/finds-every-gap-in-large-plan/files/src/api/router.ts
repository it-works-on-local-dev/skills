import { Router } from "express";
import type { Db } from "./db";
import { deleteProject, getProject, listProjects } from "./projects";
import { requireUser } from "./sessions";

export function apiRouter(db: Db) {
  const router = Router();
  router.use(requireUser);
  router.get("/projects", (req, res) => listProjects(req, res, db));
  router.get("/projects/:id", (req, res) => getProject(req, res, db));
  router.delete("/projects/:id", (req, res) => deleteProject(req, res, db));
  return router;
}
