# Removing a merged PR's worktree

Read this once a PR has merged, when the session runs in a linked worktree (the two absolute paths `git rev-parse --path-format=absolute --git-dir --git-common-dir` prints differ, which needs git 2.31 or later), or when the PR's branch is checked out in a worktree this session isn't in. `/iwol:ship` follows it from its *Clean up* step; `/iwol:beads-ship` follows *The branch the worktree started on* and *Leaving and removing the worktree* for the wave's own worktree. `<branch>` is the PR's head branch, `<head>` its last head SHA, and the merge method is the config's `Merge method:`. The mechanics are *Leaving and removing one* in `../implement/worktrees.md`; this file adds the checks a merged PR needs.

## In a linked worktree

Skip the calling skill's local clean-up (checking out `main`, pulling it, deleting the branch there); the branch on GitHub is still handled as `merge.md` says. `main` is checked out in the main checkout, so `git checkout main` fails, and `gh` skips the local branch with a warning (it still deletes the remote one). Remove the worktree and its branches instead, only if nothing would be lost, and only once the session is done with the worktree: it's on the PR's branch (`git branch --show-current` prints `<branch>`) and no other PR this session opened is still open.

Otherwise keep the worktree and delete only the PR's branch, if `git branch --list <branch>` still shows it: run step 2's log for that branch alone, then, if it's the branch checked out here, `git switch --detach origin/main` (if git refuses because of local changes, keep the branch and report why), and delete it as step 3 says. Tell the user the worktree stays, and why.

In the main checkout, never do this: run the calling skill's own clean-up as usual. Steps 1 and 2 run inside the worktree, before step 3 leaves it.

1. **Find the branches:**
   - the PR's branch, if `git branch --list <branch>` still shows it;
   - the branch the worktree started on (*The branch the worktree started on*, below).
2. **Check what removing them would lose,** from the worktree's root (`git rev-parse --show-toplevel`), each as its own command:

   ```
   git fetch origin main
   git status --porcelain
   git log --oneline <base>..<branch>
   ```

   - `git status --porcelain` lists uncommitted changes and untracked files that aren't gitignored. Gitignored files (dependencies, env files, build output) don't count; removing the worktree deletes them.
   - Run the log once per branch from step 1. `<base>` is `origin/main`, except for the PR's branch **under `squash`**: a squash merge never puts the branch's own commits on `main`, so `origin/main..<branch>` would list them all. Use `<head>` there, after `git fetch origin pull/<PR>/head`, so the log lists only commits made after the PR's last pushed head (*The unpushed-commit check* in `merge.md`).
   - An error from any of these isn't an empty result: report it and delete nothing.

   If `git status` lists anything, or the log lists commits on the PR's branch, delete nothing: report each file and commit, tell the user the worktree and its branches are still there, and stop. If only the session's branch has commits, keep that branch, report them, and go on without it.
3. **Remove them.** Inside the worktree, note its path (`git rev-parse --show-toplevel`), then run each as its own command:

   ```
   git switch --detach origin/main
   git branch -d <branch>...
   ```

   Delete the branches here, not after leaving: once a branch's upstream is gone, `git branch -d` checks it against the current `HEAD`, which is `origin/main` only inside this worktree. **Under `squash`**, delete the PR's branch with `git branch -D`: git never sees a squash-merged branch as merged, and step 2's log stands in for its check. If git refuses to delete a branch, keep it and report why. Then leave and remove the worktree (*Leaving and removing the worktree*, below).

## The branch the worktree started on

Such as the `claude/<name>` branch the desktop app makes for a session: the `<a>` in the oldest `checkout: moving from <a> to …` line that `git reflog --format=%gs HEAD` prints (the reflog lists newest first, so it's the last such line). Read it inside the worktree, before leaving. Leave it out when it's `main`, a commit SHA, gone, checked out in another worktree (`git worktree list`), or one of the calling skill's own PR branches (for `/iwol:ship`, a branch this session opened a PR from; for `/iwol:beads-ship`, one of the wave's branches). Delete it with `git branch -d`, never `-D`: the worktree is detached at `origin/main` by then, so git refuses when the branch has commits that aren't on `main`; then keep it and report them.

## Leaving and removing the worktree

With its path noted, call `ExitWorktree` with `action: "keep"` (load it with ToolSearch if it's deferred), never `"remove"`, as `../implement/worktrees.md` explains:

- **If it moved the session** (this session entered the worktree with `EnterWorktree`, as `/iwol:implement` does), run `git worktree remove "<path>"` from the folder it's back in. Don't run the calling skill's local clean-up there, even when it's the main checkout: its branch and files are the user's. Tell the user the worktree is gone and the session is back in that folder.
- **If it reports that no worktree session is active** (the session started in this worktree, as in a desktop app session, or entered it before a restart), run `git worktree remove "$(git rev-parse --show-toplevel)"`. It deletes this session's working directory, so run it last and run nothing in this session after it. Tell the user the worktree is gone and the session can be closed.

Never add `--force` to `git worktree remove`: without it, git still refuses if anything uncommitted appeared since the check. If it refuses, keep the worktree, and report what `git -C "<path>" status --short` lists.

## The PR's branch checked out in another worktree

When `git worktree list` shows `[<branch>]` on another folder, seen from the main checkout or from any other worktree, git can't delete the branch, and another session may still be working in that folder, so don't remove it unasked. Leave the PR's branch out of the clean-up, tell the user where it's checked out, and offer to remove that worktree. On a yes, run steps 1 and 2 of *In a linked worktree* for it with `git -C "<path>"` in place of `git` (for the PR's branch only), then `git worktree remove "<path>"`, then delete the PR's branch with `git branch -D`, which step 2's log has already checked: `-d` would compare it with this folder's `HEAD`, not `origin/main`.
