import type { NextFunction, Request, Response } from "express";
import { verify } from "./signing";

// The session is a signed cookie holding the user's id. Nothing is stored on the server.
export function requireUser(req: Request, res: Response, next: NextFunction) {
  const userId = verify(req.cookies.session);
  if (!userId) {
    res.status(401).json({ message: "Sign in to continue." });
    return;
  }
  req.user = { id: userId };
  next();
}
