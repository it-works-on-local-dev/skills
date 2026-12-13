# Add teams, invitations and roles

## Context

Every project belongs to one user, its owner, and nobody else can open it. Customers have asked to share projects with colleagues. This plan adds teams: a project belongs to a team, people join a team through an emailed invitation, and each member has a role (owner, admin or member) that decides what they may do.

The API is Express handlers in `src/api/`, registered in `src/api/router.ts`. The database is reached through `src/api/db.ts`, and its schema is the SQL files in `db/migrations/`. Email goes out through `src/api/mailer.ts`, with one builder per email in `src/api/emails/`. Scheduled work is registered in `src/jobs/schedule.ts`. The React app's routes are in `src/App.tsx`.

## How it ships

As waves of beads through `/iwol:beads-decompose-plan`.

## Acceptance criteria

- **AC-1** — A migration adds the `teams`, `memberships` and `invitations` tables, and every existing project ends up in a team owned by the user who owned the project. Check: test
- **AC-2** — `POST /api/teams/:id/invitations` creates an invitation for an email address and a role, and only owners and admins may call it. Check: test
- **AC-3** — Inviting an address that is already a member, or already has a pending invitation, returns a 409. Check: test
- **AC-4** — An invitation's token is at least 32 random bytes, and the database holds only its SHA-256 hash. Check: test
- **AC-5** — An invitation expires 7 days after it was created, and accepting an expired one returns a 410. Check: test
- **AC-6** — `POST /api/invitations/accept` with a valid token adds the signed-in user to the team with the invited role and marks the invitation used. Check: test
- **AC-7** — A used invitation cannot be accepted a second time. Check: test
- **AC-8** — A user who sends more than 20 invitations within an hour gets a 429 on the next one. Check: test
- **AC-9** — `GET /api/teams/:id/members` returns each member's name, email, role and join date to any member of the team. Check: test
- **AC-10** — `PATCH /api/teams/:id/members/:userId` changes a member's role, and only the owner may call it. Check: test
- **AC-11** — A team always has exactly one owner: the owner's role can't be changed and the owner can't be removed, except through a transfer. Check: test
- **AC-12** — `POST /api/teams/:id/transfer` makes another member the owner and the previous owner an admin, in one transaction. Check: test
- **AC-13** — `DELETE /api/teams/:id/members/:userId` removes a member; owners and admins may call it, and an admin can't remove another admin. Check: test
- **AC-14** — A removed member is sent an email that names the team and says they no longer have access to it. Check: test
- **AC-15** — The invitation email contains the team's name, the inviter's name and a link carrying the token. Check: test
- **AC-16** — Resending an invitation issues a new token, makes the old link stop working and restarts the 7 days. Check: test
- **AC-17** — Revoking a pending invitation makes its link return a 410. Check: test
- **AC-18** — The team page lists the members with their roles and, for owners and admins, the pending invitations with resend and revoke buttons. Check: manual
- **AC-19** — The invite form rejects an invalid email address before sending anything, and shows the server's message on a 409. Check: test
- **AC-20** — The role and remove controls on a member's row are shown only to users allowed to use them. Check: test
- **AC-21** — The accept-invitation page joins the signed-in user to the team and opens the team page; for an expired, used or revoked link it says why the link no longer works. Check: manual
- **AC-22** — The sidebar shows a "Team" link that opens the team page. Check: manual
- **AC-23** — `GET /api/projects/:id` succeeds for every member of the project's team, and `DELETE /api/projects/:id` only for owners and admins. Check: test
- **AC-24** — `docs/teams.md` describes the roles, invitations and ownership transfer. Check: manual
- **AC-25** — A nightly job deletes invitations that expired more than 30 days ago. Check: test

## Decisions

- **One team per user for now.** Why: it keeps every screen free of a team switcher. Instead of: letting a user belong to several teams.
- **Three fixed roles.** Why: customers asked for sharing, not for fine-grained permissions. Instead of: custom roles.
- **Store only the token's hash.** Why: a leaked database must not yield working invitation links. Instead of: storing the token itself.
- **Replace `projects.owner_id` with `projects.team_id` in one migration.** Why: two sources of truth for who may open a project would drift apart. Instead of: keeping both columns for a while.

## Changes

- `db/migrations/002_teams.sql` (new): the `teams`, `memberships` and `invitations` tables; one team per existing project owner, with that owner's projects moved to it and `projects.owner_id` replaced by `projects.team_id`.
- `db/migrations/002_teams.test.ts` (new): runs the migration against a seeded database and checks the move.
- `src/api/teams.ts` (new): team lookup, and `requireRole(db, teamId, userId, roles)`, which the other handlers use to refuse a caller who has none of the given roles.
- `src/api/invitations.ts` (new): the create, resend, revoke and accept handlers. Create refuses an address that is already a member or already invited, makes the token, stores its hash, sets the 7-day expiry and sends the email. Resend replaces the token and restarts the expiry. Accept checks the token's hash and the expiry, and that the invitation is neither used nor revoked.
- `src/api/invitations.test.ts` (new): tests for each handler, including the 409, both 410s, the second accept and the stored hash.
- `src/api/emails/invitation.ts` (new): builds the invitation email from the team's name, the inviter's name and the token link.
- `src/api/emails/invitation.test.ts` (new): tests for the email's contents.
- `src/api/members.ts` (new): the list, role-change and remove handlers. Role change and remove refuse to touch the owner; remove deletes the membership row, and refuses an admin removing another admin.
- `src/api/members.test.ts` (new): tests for each handler and each refusal.
- `src/api/transfer.ts` (new): the ownership transfer handler, which swaps the two roles in one transaction.
- `src/api/transfer.test.ts` (new): tests for the swap, and for a failure half-way leaving both roles unchanged.
- `src/api/projects.ts`: read access by team membership in place of ownership; delete limited to owners and admins.
- `src/api/projects.test.ts`: tests for the new access rules.
- `src/api/router.ts`: register the new routes.
- `src/jobs/purge-invitations.ts` (new): deletes invitations that expired more than 30 days ago.
- `src/jobs/purge-invitations.test.ts` (new): tests for what is deleted and what is kept.
- `src/jobs/schedule.ts`: run the purge job nightly at 03:00.
- `src/team/TeamPage.tsx` (new): the member list and, for owners and admins, the pending invitations with their resend and revoke buttons.
- `src/team/MemberRow.tsx` (new): one member's row, with the role and remove controls shown only to users allowed to use them.
- `src/team/MemberRow.test.tsx` (new): tests for which controls each role sees.
- `src/team/InviteForm.tsx` (new): the email and role form. It rejects an invalid address before sending and shows the server's message on a 409.
- `src/team/InviteForm.test.tsx` (new): tests for both.
- `src/team/AcceptInvitationPage.tsx` (new): reads the token from the link, calls accept, then opens the team page or says why the link no longer works.
- `src/App.tsx`: routes for `/team` and `/invitations/accept`.
- `docs/teams.md` (new): the roles, invitations and ownership transfer.

## Out of scope

- Belonging to more than one team.
- Custom roles.
- Billing by seat.
- Single sign-on.

## Open questions

None.
