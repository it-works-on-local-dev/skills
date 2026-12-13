# Closing the wave and cleaning up

Read this when Step 1's list reaches item 11, every bead's PR having merged and the wave's refresh being done or not needed (do *Stage — Close the wave*), or item 1, the sub-epic being closed with some of the wave's branches or worktrees still there (do only *Stage — Clean up*).

`<ship>` is `../ship` from this file's folder. Under `CI: none`, step 2 of *Stage — Close the wave* is skipped, and its report says so.

## Stage — Close the wave

1. Confirm that every child bead is closed, every bead with files has a merged PR, and, when the config ships a generated file once per wave, the wave's refresh is done (`refresh-done yes`; see `generated-once-per-wave.md`).
2. If the config says `CI: none`, skip this step: no workflow checks the merged wave, and the report below says so. Otherwise, find the one CI run that tells whether the merged wave is green on `main`. Each PR's CI ran against an older `main`, so the merged result hasn't been checked yet. **The wave's merges** are every bead's `Merged in PR` commit and, when there is one, the sub-epic's latest `Refresh merged in PR` commit. A run **covers** a merge when its `headSha` contains it (`git merge-base --is-ancestor <merge sha> <headSha>`).

   Read the runs once: run `git fetch origin`, then `gh run list --workflow <workflow file> --branch main --event push --limit 50 --json databaseId,headSha,status,conclusion`, with the CI section's workflow file, so no other workflow's run, such as a release run or a review run for another PR, stands in for CI. `--event push` keeps only runs from pushes to `main`: `--branch` alone also matches a `pull_request` run from a fork's own `main`, whose commit isn't on `main`, and `schedule` or `workflow_dispatch` runs, which say nothing about whether a run is coming for a merge. The list is newest first. If no run in it is on `main`'s head (`git rev-parse origin/main`) and the head landed 10 minutes ago or less (`git log -1 --format=%cI origin/main`), CI may not have started on it: say so and end the run as *Ending a run* in `SKILL.md` says, which watches for its run. Older than that, no run is coming for it, and `main`'s earlier commits are older still, so from here on a commit with no run is one the workflow skipped: through a `paths` filter, a skip-CI marker in its commit message, or no trigger on pushes to `main` at all.

   **The run that tells** is then the first run in the list that covers any of the wave's merges. Every push to `main` adds to the same history, so that run is on the latest commit CI ran on since the wave began merging, and it checked together every merge it covers. A merge it doesn't cover landed after it and got no run of its own, or that run would come first in the list: the workflow skipped it, as a `paths` filter may for a docs-only bead or for the refresh PR, which always merges last. An older run, red or green, says nothing the run that tells doesn't: a failure a later run superseded doesn't block the close, and when CI skipped every commit after a red run on the wave's earlier merges, that red run is the run that tells. Then:
   - **No run covers any of the wave's merges:** nothing on `main` has checked the wave, for example because the workflow doesn't run on pushes to `main`, or skipped every one of the wave's merges and every commit since. This is the only case for skipping the CI read. Tell the user, and with their OK skip this step as under `CI: none`, with the same line in the report below; without it, end the run.
   - **The run that tells hasn't completed** (its `status` is `queued`, `in_progress` or anything but `completed`): say so and end the run as *Ending a run* says, which watches that run. A run shows `in_progress` once any of its jobs has started, such as a picker job, even while a gating job waits for a runner, so first read its jobs once (`gh run view <run-id> --json startedAt,jobs`, with the list's `databaseId`). A gating job still `queued` there is handled as *A queued gating job* in `ci-failures.md` says, with this run's `startedAt`.
   - **The run that tells completed with `success`:** the merged wave is green on `main`. Note the wave's merges it doesn't cover, if any, for the report below, and go on.
   - **The run that tells completed with any other conclusion** (`failure`, `cancelled`, `timed_out`, `startup_failure` and the like): don't close anything, even when it doesn't cover every one of the wave's merges. Show the user the failure and sort it out with them, as *A red run on `main`* in `ci-failures.md` says.
3. Do **Clean up**, below. If it stops, end the run as *Ending a run* says, which offers the next run at once, without closing the sub-epic. The next run comes back here and the clean-up picks up where it stopped.
4. Write the wave's retrospective as `retrospective.md`, next to this file, says; read it now, since no other stage needs it. It's one comment on the epic, built only from what the wave recorded, and it asks the user nothing. Then close the sub-epic: `bd close <sub-epic> --reason "All bead PRs merged: #<n>, #<n>, …. <one line on verification and manual testing>"`, naming any refresh PRs after the bead PRs (`refresh #<n>`). A `Refresh merged in PR` comment that names a bead PR, as in a one-bead wave, isn't a refresh PR: don't list that PR again.
5. Report briefly:
   - The wave is done, with the PR links.
   - Under `CI: none`, or when the user agreed to skip the CI read because no run on `main` covered any of the wave's merges, that no CI checked the merged wave, so nothing has run the beads together on `main`.
   - When the run that tells didn't cover every one of the wave's merges, the PRs whose merges it left out: the workflow skipped them on `main`, so no CI ran with them there.
   - What the clean-up removed, and anything it left for the user to decide.
   - The findings deferred to later beads, one line each: Step 1's `deferred` lines marked `later` (a deferral to one of this wave's repair beads isn't one), and the triage items deferred straight from this wave's PRs, which `wave-state.sh --bd-only --deferred-from-pr <sub-epic-id>` lists as `deferred-from-pr` lines.
   - The retrospective's `Counts:` line and what it proposes, or that it proposes nothing.
   - The next step, in a new session: the next wave is `/iwol:beads-implement`'s to start, never this skill's. Give it as a lead-in line and the command in a `text` block with the real id:

     ```text
     /iwol:beads-implement <next sub-epic id>
     ```

   If this was the epic's last open sub-epic, say the whole epic is complete and ask whether to close it.
6. Last, remove this session's own worktree, as step 7 of *Stage — Clean up* says.

## Stage — Clean up

Runs once every bead's PR has merged, just before the sub-epic closes. Their work is on `main`, so the clean-up needs no confirmation. It stops and asks at the first thing that doesn't check out, and the run then ends as *Ending a run* says, which offers the next run at once. Every step skips what's already done, so a re-run after a stop picks up where it left off; if the wave branch is already gone, skip step 2.

**No `--force`, with four exceptions.** `git branch -D` is a forced delete, and the clean-up uses it only where a check stands in for git's own, and only once that check has passed: on the wave branch, after step 2; on the refresh branch, under either merge method, after one of step 5's checks; and, under `squash`, on a bead branch after its unpushed-commit check (step 5), and on a leftover branch the user named after its content check (step 7). Every other branch is deleted with `git branch -d`, and no worktree is removed with `--force`. Never touch `main`, or any branch or worktree that isn't this wave's, without asking, and delete such a branch or worktree only when the user names it.

1. **Collect the wave's branches.** The wave branch is `git branch --list 'feature/<sub-epic-id>-*'`, and each bead branch is its PR's `headRefName`. Check that every one of those PRs is `MERGED`. Find the refresh branch by its name, not through its PRs, since every refresh PR, and a `Refresh not needed` attempt, uses the one name: `git branch --list 'chore/<sub-epic-id>-refresh-generated-files'`, and on GitHub `git ls-remote --heads origin chore/<sub-epic-id>-refresh-generated-files`. Step 1's `branch` lines (which read GitHub live) and `worktree` lines list what's still here. Steps 3 and 4 treat the refresh branch like a bead branch; steps 5 and 6 delete it by their own checks. Under `squash`, also note each PR's `headRefOid` (`gh pr view <n> --json state,headRefName,headRefOid`) for steps 5 and 6, and expect bead branches that are already gone locally, on GitHub, or both: GitHub, or gh's `--delete-branch`, may have deleted them at the merge. Later steps skip those.
2. **Check nothing was left behind.** Run `git fetch origin --prune`, merge `origin/main` into the wave branch (other PRs may have landed while the wave waited; if it conflicts, read `wave-branch-conflicts.md`), then run `git diff --stat origin/main <wave-branch>`, leaving out any generated file the config ships once per wave with a `':(exclude)<file>'` pathspec after `-- .`: the refresh PR shipped it, and a rebuild on the wave branch can differ from it once other PRs have landed. It must print nothing. If it lists files, stop and show them: part of the wave never reached a PR.
3. **Step off the branches.**
   - In the wave's worktree, where this session runs once it has entered it: `git switch --detach origin/main`, because `main` is checked out in the main checkout.
   - In the main checkout, only when it holds the wave branch or a bead branch, as for a wave started before waves had their own worktrees: `git switch main && git pull --ff-only`.
   - Leave the branch of any other checkout this session runs in alone, such as a main checkout on other work or the desktop app's worktree for the session.

   If git refuses because of local changes, stop and show them.
4. **Remove the wave's worktrees.** For every worktree checked out on the wave branch or a bead branch (`git worktree list`), other than this session's own, run `git worktree remove <path>`. If git refuses because of uncommitted changes, stop and show `git -C <path> status --short`. Finish with `git worktree prune`.
5. **Delete the local branches.**
   - Bead branches, skipping any already gone locally:
     - `merge`: `git branch -d`. They're merged, so git agrees.
     - `squash`: git never sees a squash-merged branch as merged, so `-d` refuses. First run *The unpushed-commit check* in `<ship>/merge.md` for the branch, with the PR's `headRefOid` as `<head>`: it fetches `pull/<n>/head`, and `git log --oneline <headRefOid>..<bead-branch>` must print nothing. If it prints commits, or either command fails, stop and show them. Otherwise delete it with `git branch -D <bead-branch>`.
   - The wave branch: `git branch -D`. Its commits aren't the ones on `main`, but step 2 proved all its content is there.
   - The refresh branch, if it's there, under either merge method. It may hold several refreshes and merges of `origin/main`, and a later PR may have changed its files on `main`, so it passes when either check does:
     - it holds nothing beyond the latest merged refresh PR's head: `git log <that PR's headRefOid>..<refresh-branch>` prints nothing;
     - merging it into `main` would change nothing: `git merge-tree --write-tree origin/main <refresh-branch>` succeeds and prints the same tree as `git rev-parse 'origin/main^{tree}'`.

     Then delete it with `git branch -D`, which the checks stand in for. If neither passes, stop and show `git diff origin/main...<refresh-branch>`.
6. **Delete the bead branches on GitHub:** `git push origin --delete <bead-branch>` for each, skipping any already gone. Under `squash`, first run the same unpushed-commit check on `origin/<bead-branch>`, as `merge.md` says for the branch on GitHub, and stop and show any commits it prints. Delete the refresh branch on GitHub with `git push origin --delete <refresh-branch>`, if it's there, once one of step 5's checks passes for `origin/<refresh-branch>`. A merged PR's branch can be restored from the PR page if it's ever needed.
7. **List leftovers, and ask.** Look for other worktrees whose branch is already merged into `origin/main` and that have no uncommitted changes, for example a session worktree left on one of this wave's commits.
   - `merge`: `git branch --merged origin/main` lists those branches.
   - `squash`: git doesn't see squash-merged work as merged, so check each other worktree's `HEAD` by content instead, detached ones included. It's a leftover when merging it into `main` would change nothing: `git merge-tree --write-tree origin/main <HEAD>` succeeds and prints the same tree as `git rev-parse 'origin/main^{tree}'` (git 2.38 or later).

   They may belong to other sessions, so list them and remove only the ones the user names, with `git worktree remove` and `git branch -d` for their branch (under `squash`, `git branch -D`, which the content check above allows).

   **This session's own worktree**, which step 4 left alone, goes without asking when it's the wave's (`.claude/worktrees/<sub-epic-id>-<title>`), since it's this wave's; any other, such as a desktop app worktree the session started in, goes only if the user names it. Remove it last, as `/iwol:ship` does: once the sub-epic is closed, the report given and, on the epic's last wave, the epic closed or left open as the user says (*Stage — Close the wave*, steps 4 to 6). Then, inside the worktree:
   - Delete the branch it started on, as *The branch the worktree started on* in `<ship>/worktree-cleanup.md` says (the wave's own branches are step 5's).
   - Note its path (`git rev-parse --show-toplevel`), call `ExitWorktree` with `action: "keep"`, and remove it as *Leaving and removing the worktree* there says.
