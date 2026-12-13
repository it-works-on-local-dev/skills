---
name: run-side-quest
description: Do a single task (a bead or a free-form prompt) in its own named worktree off the base branch, commit it to a local branch without pushing, remove the worktree but keep the branch, and tell the user how to pick the branch up. Use when the user runs /iwol:run-side-quest <bead-id or prompt>.
argument-hint: <bead-id | prompt>
disable-model-invocation: true
---

# /iwol:run-side-quest

Do one task off to the side: a bead, or a free-form prompt such as "update the docs to mention the new tools". It's done in a worktree of its own, cut from the base branch, and committed to a local branch that's never pushed. Then the worktree is removed, the branch is kept, and the session is back where it started, with its own folder untouched.

Read `.claude/iwol-config.md` first. If it's missing, stop and ask the user to run `/iwol:setup`, which creates it, giving the command in a `text` block. If a line this skill needs is missing from it, stop and ask the user to run `/iwol:setup` to add it, giving the command in a `text` block. In these steps, `main` means the base branch the config names, and `origin/main` means that branch on `origin`. The lines it reads: in the Git and GitHub section, the base branch, `Worktrees:`, `Worktree setup:` and `PR title format:`; in Checks, `Full check:` and `Format:`; and the Files to leave alone section.

Read `../implement/worktrees.md` before Step 2. It holds the naming rule and the steps for creating, entering, leaving and removing a worktree that every iwol skill follows. `cd` into the worktree isn't enough, since the shell goes back to the session's folder after every command; that's why it enters the worktree with `EnterWorktree`.

## Step 0 — Require an argument

If the argument is empty, stop and ask for a bead id or a prompt. Do nothing else until you have one.

## Step 1 — Work out what the argument is

Don't try to detect bead ids strictly. If the argument is a single token that looks like a bead id, try `bd show <argument>`. If it resolves, it's a bead: its title and description are the task. Otherwise (no match, `bd` isn't there, or the argument is clearly a sentence), the whole argument is the prompt.

## Step 2 — Work out the names

Branch `<prefix>/<description>`, worktree `.claude/worktrees/<prefix>-<description>`, as `/iwol:implement` names them, so that `/iwol:implement` and `/iwol:ship` take the branch afterwards. Pick the prefix from the table in `../ship/naming.md` by what the work is; anything that doesn't clearly fit is `chore`, so don't ask.

- **A prompt:** `<description>` is the prompt shortened to a few words, dropping filler such as "the", "a" and "some", put through the `<description>` rule in `worktrees.md`.
- **A bead:** `<description>` is `<bead-id> <title>`, the id and the bead's title together, put through the same rule as one string. The id goes through it too, since `/iwol:implement <branch>` puts the whole description through the rule again and has to land on the same name: a dotted id such as `proj-a1b2.1.3` becomes `proj-a1b2-1-3`, and the 40-character cut applies to the id and the title together. Example: bead `proj-a1b2.1.3` "Add the export button" becomes `feat/proj-a1b2-1-3-add-the-export-button`.

State the branch and the worktree in one line, so the user can correct them, but don't wait for a yes.

Run `git fetch origin`, then check that the names are free: no branch `<branch>` here or on `origin` (`git branch --list <branch>`, `git ls-remote --heads origin <branch>`), no PR that has used it (`gh pr list --head <branch> --state all --json number` prints `[]`), and no folder at the worktree's path. If any is taken, add a word that tells the two apart, put the whole description through the rule again (the extra word can push it past 40 characters), say the new names, and check again.

## Step 3 — Create the worktree and move in

1. Check that `.claude/worktrees/` is git-ignored: `git check-ignore -q --no-index .claude/worktrees/probe` must succeed. If it doesn't, stop and ask the user to run `/iwol:setup`, which adds the rule, giving the command in a `text` block.
2. Create the worktree as `worktrees.md` *Creating one* says, with `-b <branch> origin/main`, then enter it as *Entering one* says and prepare it there as the config's `Worktree setup:` line says. If setup fails, report the error and stop; the worktree stays for the user to fix or remove.

## Step 4 — Do the task

Do the work inside the worktree, and only the task. If it turns out to need a decision the bead or prompt doesn't settle, ask rather than guess.

## Step 5 — Check and commit

1. Run the config's `Format:` command (skip it when it's `none`), then its `Full check:`, and report the result. The full check, not the narrowest ones `/iwol:implement` runs: this branch is never pushed, so no CI run will check the commit before it's handed over.
2. **If the check fails,** show what failed and stop. Fix it within the task if the user asks; commit with the check still failing only if the user says so.
3. Stage the task's files by name (never `git add -A` or `git add .`, and never a path in Files to leave alone) and commit on `<branch>`, with a message written as `../ship/naming.md` says for the config's `PR title format:`. Never push.

## Step 6 — Leave and remove the worktree

First, still inside the worktree, collect what the hand-off needs: `git log --oneline origin/main..<branch>`, and the Full check result from Step 5. In one case below, removing the worktree is the last command the session runs, so Step 7 must report from these without running anything.

`git status --short` must list nothing, apart from the untracked files Files to leave alone lists. If it lists anything else, stop and show it, and keep the worktree.

Otherwise leave and remove the worktree as `worktrees.md` *Leaving and removing one* says: `ExitWorktree` with `action: "keep"`, then `git worktree remove "<path>"` from the folder the session is back in. When `ExitWorktree` reports that no worktree session is active (the session entered the worktree before a restart, which can happen since Steps 4 and 5 stop for the user), remove it from inside instead, as the last command the session runs, and tell the user the session can be closed. Never add `--force`. Delete no branch: the branch is what this skill hands over.

## Step 7 — Hand off

Tell the user, from what Step 6 collected and without running another command:

- The branch, and what's on it (the log from Step 6).
- The Full check result, and, if the commit went in with it failing, that it did.
- Whether the worktree was removed, or why it was kept.
- How to pick the branch up: `/iwol:implement` in a later session gives it a worktree again (its Step 2 picks up a branch that exists but isn't checked out and, since it has commits, reports what's there and waits), and `/iwol:ship` run there ships it. Give the command in a `text` block with the real branch:

  ```text
  /iwol:implement <branch>
  ```

  To look at it or carry on by hand instead, the user switches to the branch in the main checkout. Give that in a `text` block too, with the real branch: a `bash` block's Run button would switch the session's own folder, not the main checkout.

  ```text
  git switch <branch>
  ```

  `/iwol:ship` opens a PR from the branch's commits only in the worktree `/iwol:implement` made for it.

## Non-goals

- Never push, and never open a PR. That's `/iwol:ship`.
- Never switch the main checkout's branch or change its files, nor those of the folder the session started in.
- Never rename the session.
- Don't claim, update or close the bead. The hand-off names its branch; the bead's status is the user's call.
- Don't create the worktree with `EnterWorktree`'s `name`; `worktrees.md` says why.
