# Projects

A project belongs to the user who created it, its owner. Only the owner can open or delete it: `GET /api/projects/:id` and `DELETE /api/projects/:id` return a 404 to anyone else.
