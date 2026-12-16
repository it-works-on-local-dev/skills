# iwol config for this repository

## Checks

The orchestrator runs these itself; sub-agents never do.

- **Full check:** `actionlint && claude plugin validate . && claude plugin validate plugins/iwol && tmp=$(mktemp -d) && sh plugins/iwol/agent-template/generate.sh "$tmp" && diff -r "$tmp" plugins/iwol/agents`
- **Database:** none.
- **Finding every failure:** the four checks run in sequence, so the first failure stops the check; run each one on its own to see all failures.
- **Format:** none.
- **Format check:** none.
- **Post-wave refresh:** none.
- **Acceptance check:** none.

## Generated files

Rebuilt by tooling, never copied between branches, and allowed to be touched by more than one bead in a wave.

| File | Rebuild when | Rebuild with | Restore the wave branch with | Ships |
| --- | --- | --- | --- | --- |
| `plugins/iwol/agents/bead-*.md` | `plugins/iwol/agent-template/bead-worker.md` or `generate.sh` changed | `sh plugins/iwol/agent-template/generate.sh` | `sh plugins/iwol/agent-template/generate.sh` | `with each bead PR` |

## Local services

None.

## Files to leave alone

Always untracked here. Never stage them: none.

## Review

- **Reviewer:** the shared review workflow, called from `.github/workflows/code-review.yml`, posting as `iwol-reviewer[bot]` (GraphQL login `iwol-reviewer`).
- **Review workflow ref:** `v2`
- **Default reviewer:** `claude`
- **Claude defaults:** `opus` at `xhigh` on `sub`
- **Codex defaults:** can't be used here
- **Antigravity defaults:** can't be used here
- **Secrets passed:** `CLAUDE_CODE_OAUTH_TOKEN`
- **Approve:** yes
- **Picker job:** no
- **Resolved findings count as clean:** yes
- **Review rules:** none, read from the base branch.

## CI

- **Workflow:** `ci.yml`, gating job `check`.
- **Runs on:** hosted. CI uses GitHub-hosted runners only, so a queued job is only waiting for GitHub.
- **Recovering a stuck run:** none documented.
- **Waiting for CI:** `/iwol:ship` waits for a pushed commit's run with its `scripts/wait-for-ci.sh` and the workflow file named above, for 20 minutes (the script's `--minutes`).

## Git and GitHub

- **Base branch:** `main`. The skills use it wherever they say `main`.
- **Worktrees:** `.claude/worktrees/`, which must be listed in the tracked `.gitignore` so fresh clones ignore it too.
- **Worktree setup:** none. A fresh worktree needs nothing: the checks use only tools installed on the machine.
- **Merge method:** squash. GitHub deletes the branch on merge, so the skills don't pass `--delete-branch`. Merge commits and rebase merges are disabled on GitHub.
- **PR title format:** conventional commit (`fix:` patch, `feat:` minor, `!` major), since release-please builds the changelog from PR titles. Keep `@word` out of PR titles: release-please links every `@word` in a title to that GitHub user's profile, which leaves a bogus link in the changelog.
- **Merge order:** none.
- **Auto-merge:** never.

## Unattended runs

Unattended runs: off

## Releases

- **Release PR branch:** `release-please--branches--main`
- **Release workflow:** `release.yml`
- **Deploy workflow:** `none`
- **Production version:** `none`
- **Migrations to check before a release:** `none`
- **Rollback:** `none`

## Principles

Read at plan time by `/iwol:grill-me`, `/iwol:digest-plan` and `/iwol:beads-decompose-plan`. At most 20 lines. A line earns its place only if it is expensive to rediscover from the code and no hook, linter or CI check could enforce it; when one could, add the check instead. Past 20 lines, a new line replaces an old one. `/iwol:beads-ship`'s wave retrospective proposes lines to add and to retire.

- **Reader:** a front-end developer: define backend, data, infrastructure and cloud terms in one sentence on first use.
