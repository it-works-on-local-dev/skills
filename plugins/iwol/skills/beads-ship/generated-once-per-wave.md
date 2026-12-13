# Generated files the config ships once per wave

Read this at the start of a run whose config has a Generated files row with `once per wave` in its Ships column. It adds to the branch rules, Step 1, *Stage — Open the PRs*, *Stage — Merge* and closing the wave, and it holds *Stage — Refresh PR*.

Several bead PRs that each rebuilt such a file would conflict over it, one after another, as each merged. So bead PRs leave those files out, and one refresh PR, cut from `main` once every bead's PR has merged, rebuilds them on the merged wave and ships them. It carries nothing else. The sub-epic's refresh comments record it (*Refresh comments* in `state-formats.md`): `Refresh PR #<n>` when it opens, `Refresh merged in PR #<n> as <merge sha>` when it merges, and `Refresh not needed at <sha>` when `main` already has the files current.

**The wave's refresh is done** once the latest `Refresh merged in PR #<n> as <sha>` or `Refresh not needed at <sha>` comment names a commit that contains every bead's `Merged in PR` commit (`git merge-base --is-ancestor <bead's merge sha> <sha>` for each); Step 1's `refresh-done` line says whether it is. A bead PR that merged after it, such as a repair bead's from closing the wave, needs another refresh PR.

## On bead branches

Leave the file off bead branches. Don't rebuild it there, and before each push check that the bead branch leaves it as its merge base with `origin/main` has it (`git diff --quiet $(git merge-base HEAD origin/main) HEAD -- <file>`). If it doesn't, as on a PR opened before the file shipped once per wave, put the merge base's version back with `git restore --source=$(git merge-base HEAD origin/main) --staged --worktree -- <file>`, which also removes files the merge base doesn't have. Check the index against the merge base (`git diff --cached --quiet $(git merge-base HEAD origin/main) -- <file>`), then commit it with the rest.

## A one-bead wave

A wave whose child beads include exactly one that changed files (Step 1's `one-bead-wave yes`) is the exception: its one bead PR has nothing to conflict with, so it carries the files, and the wave needs no refresh PR.

- **Its branch:** on that bead's branch, handle every row that ships once per wave as `with each bead PR` (*Branches* in `SKILL.md`), whether or not the bead's `Files:` comments list it: rebuild it after copying the bead's files, commit it with them, and restore the wave branch's state afterwards. Skip the merge-base check above for that PR.
- **Its PR body:** add the line `Also carries <files>, rebuilt with <command>, since this is the wave's only PR.` Whenever a push puts the files on a bead PR or takes them off, add or remove that line to match, with `gh pr edit <n> --body-file <file>` and the body written to a file outside the worktree.
- **Its merge:** after its `Merged in PR` comment, check that the merge changed one of those files: run `git fetch origin`, then `git diff --quiet <merge sha>^ <merge sha> -- <files>`, which fails when it did. If it did, the bead's PR carried their rebuild: also add `bd comments add <sub-epic-id> "Refresh merged in PR #<n> as <merge sha>"` with the same number and sha, which makes the wave's refresh done, and Step 1 goes straight to **Close the wave**. If it didn't, as for a PR opened before the files shipped this way or a rebuild that had nothing to change, add nothing: the wave's refresh isn't done, so *Stage — Refresh PR* still runs, and ends in `Refresh not needed` when `main` already has them current.
- **Count the beads afresh** each time you apply this section. Once a second bead with files exists, such as a repair bead, the wave isn't a one-bead wave any more, and every PR leaves the files out as above. The first bead's PR, if it's still open, gets the merge base's version back on its next push, as a PR opened before the file shipped once per wave does. If it merges with no push in between, it carries the files, which does no harm: no other PR carries them. A repair bead's PR that merges after it needs a refresh PR, as above.

## Step 1

- **The refresh PR** is the one the sub-epic's latest `Refresh PR #<n>` comment names (Step 1's `pr refresh` line). If it merged with no `Refresh merged in PR` comment after it (`merged-unrecorded refresh`), add that comment as *Stage — Merge* would. If it was closed without merging (`closed-unmerged refresh`), ask the user whether to reopen it or open a new one.
- **A one-bead wave** usually has no `Refresh PR #<n>` comment: its bead PR carries the files, so its refresh is done once that PR has merged and the sub-epic records it, and there's no refresh PR to reopen. If the wave is still a one-bead wave, its bead's PR has merged, and the sub-epic has no `Refresh merged in PR #<n>` comment naming that PR (a run stopped between *Stage — Merge*'s two comments, or someone merged it on GitHub), Step 1 prints `refresh-unrecorded` when the merge changed those files, using GitHub's merge commit when the bead has no `Merged in PR` comment yet either: add the comments as above.
- **`refresh-done after-record`:** the refresh is done once the `merged-unrecorded` and `refresh-unrecorded` lines are recorded. Record them first; the wave then goes on as if Step 1 had printed `refresh-done yes`, with no refresh PR to open.

## Stage — Refresh PR

### Opening it

Once every bead's PR has merged, the wave's refresh isn't done and no refresh PR is open:

1. Run `git fetch origin`. In the wave's worktree, create the refresh branch `chore/<sub-epic-id>-refresh-generated-files` from `origin/main`, or, if it's still there from an earlier attempt or an earlier refresh, switch to it and merge `origin/main` into it. A conflict in its files is expected once `main` has changed them since: take `main`'s side with `git checkout --no-overlay --theirs -- <files>`, then `git add -A -- <files>`, and commit the merge, since step 2 rebuilds them anyway. `--no-overlay` also removes files `main` deleted, where a plain `--theirs` fails. If an open PR is already on it (`gh pr list --head <refresh-branch> --state open`), record it with `Refresh PR #<n>` and handle it as *Moving it on* says instead.
2. Run the rebuild command of each row that ships once per wave. If that changed files outside those rows, stop and show them. Stage those files (`git add -- <files>`) and compare them with `main`, not with the branch, which an earlier attempt may have left holding an unpushed or unmerged refresh commit: `git diff --cached --quiet origin/main -- <files>`. If they match `main`, it already has them current: put the branch's files back (`git restore --staged --worktree -- <files>`), add `Refresh not needed at <sha>` on the sub-epic, with `<sha>` the `origin/main` commit you rebuilt on, switch back to the wave branch, and carry on with Step 1's list.
3. If anything is staged (`git diff --cached --quiet` fails), commit those files with the subject `chore: refresh <files> after wave <n>` under `conventional commit`, so it stays out of the changelog, or `Wave <n>: refresh <files>` under `free`. In the body, name the command and the wave's bead PRs, then add the commit attribution line. Push with `-u`, even when there was nothing new to commit: the branch still differs from `main`. Note the push time for the watch.
4. Open the PR against `main`, with the commit's subject as its title. Body: `Refreshes <files> for wave <n> of <epic title> (<sub-epic-id>), now that its bead PRs have merged: #<n>, #<n>, …`, the command it ran, and the PR attribution line, with a `/review` line just before it only when the user asked this run for review options (*Review requests* in `SKILL.md`). Add `Refresh PR #<n>` on the sub-epic. Request a review only if the reviewer doesn't review new PRs by itself, and turn the desktop app's Auto-fix off on it, as Step 1 says.
5. Switch back to the wave branch, and end the run as *Ending a run* says, which watches the refresh PR's CI and review.

Whenever this stage switches back to the wave branch, restore its state with the config's restore command for each file it rebuilt.

### Moving it on

Step 1's items 6–9 treat the open refresh PR like a bead PR, except:

- **Sync with main** when it conflicts with `main`, or once a bead's PR merges that its branch doesn't contain (Step 1's `refresh-unsynced`): merge `origin/main` into the refresh branch, resolving a conflict in its files as step 1 does, then run step 2's rebuild again, commit, push and request a review (*Review requests*). Switch back to the wave branch afterwards.
- **Triage:** it has no bead, so its items get no `Finding` comments and never go to fix mode. A Fix item that a fresh rebuild settles, such as stale output, is fixed by syncing as above, then replying `Fixed in <sha>: …` and resolving the thread. An item that needs any other change can't be fixed on this PR: it's a Repair (`shared-causes.md`), or a Defer to a later bead. A failing check the wave's merged code causes is a Repair, and the refresh PR syncs once the repair bead's PR merges. One a PR from outside the wave broke goes to Triage's **Broken by another PR**, where the wave's side is a Repair.
- **Merge:** ready under *Stage — Merge*'s conditions, except the parts about its bead (its findings and status, matching the wave branch, `Waits for` comments). In their place, every bead's PR has merged and its branch contains each one's `Merged in PR` commit. Record the merge on the sub-epic, not a bead: `bd comments add <sub-epic-id> "Refresh merged in PR #<n> as <merge sha>"`. A review retry on it is recorded on the sub-epic too.

## Closing the wave

The clean-up's check that nothing was left behind leaves these files out, and the sub-epic's close reason names each refresh PR after the bead PRs, as `close-and-cleanup.md` says.
