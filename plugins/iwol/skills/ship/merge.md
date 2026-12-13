# Merging a PR

Read this when a PR's merge conditions hold and you're about to merge it. `/iwol:ship` and `/iwol:beads-ship` both follow it; "the PR" is the one being merged, `<head>` the full head SHA the calling skill checked CI (and the review) for, and `<branch>` the PR's head branch (`headRefName`). Read *Both methods*, then only the section for the config's `Merge method:`. The sections on deleting a branch, *Deleting the branch on GitHub* and each method's *Deleting the branch here*, are for `/iwol:ship`, which deletes the PR's branch right after its merge. `/iwol:beads-ship` deletes no branch when it merges: its clean-up does, after its own checks, and takes from here only *The unpushed-commit check*. `<ship>` is the folder this file is in (`../ship` from beads-ship's folder).

## Both methods

1. **Read and check, in one call.** `merge-pr.sh` does every read and check the merge needs, and prints the merge command without running it:

   ```
   bash <ship>/scripts/merge-pr.sh --method <squash|merge> --head <head> [options for the method] <PR>
   ```

   It checks that the PR is open and isn't a draft, that its head is still `<head>`, that it doesn't conflict with its base, and that the subject's read worked and gave one non-empty line. Under `merge` it also checks that the body's read worked; it doesn't check the body for content. Then it prints one line: the `gh pr merge …` command, pinned to `<head>`. If a check fails, it exits non-zero with a one-line reason; don't merge. A head that has moved sends you back to the calling skill's CI check for the new head, and, for a merge made on a clean review rather than the user's say, to a clean review of the new head too. A draft is never merged: ask whether to mark it ready. Any other refusal: stop and report it.

   **With releases**, and only when the user asks for release-please's `Release-As` override after a hand-cut hotfix, add `--release-as X.Y.Z`, with the version the user gave, never PR text. The footer has to be in the commit that reaches `main`, and the script puts it there for either method.
2. **Merge: run the printed command as a Bash call of its own,** exactly as printed. Never chain it (`;`, `&&`, `|`) with the reads or the clean-up, and never retype the subject. Three reasons:
   - The subject is in single quotes, with `'\''` for each apostrophe. In double quotes, or unquoted, the shell runs backticks and `$(…)` and expands `$VAR` in it, so a title like ``fix: handle `null` cart ids`` would land on `main` as `fix: handle  cart ids`, for good. The script quotes the subject so the shell expands none of it, and writes a body to a file; never put the PR's title or any other PR text into a command yourself.
   - In a worktree-isolated Claude Code session, the guard refuses a read chained into the merge (`SUBJECT=$(…) && gh pr merge …`).
   - Claude Code checks each part of a chained command against the allow rules. `Bash(gh pr *)` covers the merge, but no rule covers the `git` clean-up, so a chained command goes to auto mode's classifier, which has blocked a merge as "Merge Without Review". If the classifier still denies a merge made on a clean review, don't retry it in another form: report the clean review and ask the user to confirm the merge.

   `--match-head-commit <head>` makes GitHub refuse the merge if the head has moved since the checks, whatever happened between the two calls. If it refuses, go back as for a moved head in step 1. If the merge fails for any other reason (conflicts, branch protection, another required check), report it. Never use `--admin`, and never force it.

Merge with the config's method. `/iwol:ship` uses another one only when the user asks for it after you've told them what it does (each method's section says); `/iwol:beads-ship` always uses the config's, and never a rebase merge.

## Deleting the branch on GitHub

For `/iwol:ship`. The merge deletes the branch on GitHub when its command passed `--delete-branch`, or when the config says GitHub deletes the branch on merge. Otherwise delete it yourself: under `merge`, unless the config says GitHub deletes it; under `squash`, when the merge ran without `--delete-branch`, as when the unpushed-commit check found commits and the user chose to merge without it. Delete it only while the branch on GitHub is still at the PR's merged head, checked by GitHub itself at the moment of the push rather than against this clone's possibly stale `origin/<branch>`. A lease does that:

```
git push --force-with-lease=refs/heads/<branch>:<head> origin --delete <branch>
```

The lease only adds the check that GitHub still has the branch at the merged head, so run it as written, and never drop the lease to make a refused delete go through. If it deletes nothing, `git ls-remote --heads origin <branch>` says why: no output means the branch is already gone; a SHA other than the head means commits were pushed after the merge, so report them and keep the branch.

## Under `squash`

```
bash <ship>/scripts/merge-pr.sh --method squash --head <head> [--delete-branch] [--release-as X.Y.Z] <PR>
```

Pass `--delete-branch` only when the config says the skill passes it. When it says GitHub deletes the branch on merge, leave it out.

The printed command takes `--subject '<title> (#<n>)'`, the PR's title read just before, and `--body ''` (or the `Release-As` footer). They land the PR as one commit titled with the PR's title and number and with a blank body, whatever the repository's squash-merge settings, which can instead take a one-commit PR's commit subject and fill the body with the PR's commit messages or its description, which then land on `main` for good. **With releases**, that gives release-please exactly one changelog entry per PR. Never use `--merge` or `--rebase` unless the user asks after you've told them what it does: every commit on the branch lands on `main` (**with releases**, every conventional commit on the branch gets its own changelog entry, and a merge commit's default body repeats the PR title, which release-please lists a second time).

### The unpushed-commit check

A squash merge never puts the branch's own commits on `main`, so git never sees the branch as merged: `git branch -d` refuses it, and `origin/main..<branch>` lists every commit on it. So before deleting a squash-merged branch with `-D`, check that nothing was committed after the PR's last pushed head, each as its own command:

```
git fetch origin pull/<PR>/head
git log --oneline <head>..<branch>
```

The fetch makes sure git has the `<head>` commit, even when the head was pushed from elsewhere or updated on GitHub (with the head from `gh pr view <PR> --json headRefOid --jq .headRefOid` if the calling skill hasn't read it). The log must print nothing. If it prints commits, report them and keep the branch. An error from either command isn't an empty result: report it, and delete nothing until the check has run cleanly and printed nothing. For the branch on GitHub, check `origin/<branch>` in place of `<branch>`.

With `--delete-branch`, `merge-pr.sh` runs this check on the local branch, if it's there, before it prints the command: gh deletes the local branch with `git branch -D` itself, so a commit made after the PR's last pushed head would be lost. If the check finds commits, or can't run, the script refuses; report it, and don't merge with `--delete-branch` until the user decides. If they choose to merge without it, run the script again without `--delete-branch`, keep the local branch, and, in `/iwol:ship`, delete the branch on GitHub as *Deleting the branch on GitHub* says.

### Deleting the branch here

Once the check above has printed nothing, `git branch -D <branch>`, unless gh's `--delete-branch` already deleted it.

## Under `merge`

Write the subject and body formats the config's `Merge method:` line gives as jq strings, each in its own file outside the working tree (`mktemp` prints a path; write it with the Write tool, or a quoted heredoc, `<<'EOF'`). In the string, `\(.title)`, `\(.number)` and `\(.headRefName)` stand for the PR's title, number and branch, `\n` for a line break, and `\"` and `\\` for a literal `"` and `\`. An apostrophe is just `'`, since nothing in a file goes through the shell. For example, a subject file holding `"Merge pull request #\(.number) from \(.headRefName)"`:

```
bash <ship>/scripts/merge-pr.sh --method merge --head <head> --subject-format-file <file> --body-format-file <file> [--release-as X.Y.Z] <PR>
```

`--subject-format` and `--body-format` take the same strings on the command line instead, inside single quotes, where an apostrophe can't appear as it is: write it as `\u0027` inside the jq string.

The script reads the subject in a call of its own, and writes the body straight to a file from `mktemp`, outside the working tree, so the body never passes through the shell; the printed command names it with `--body-file`. It refuses when either read failed or the subject is empty, since GitHub would otherwise fall back to its default subject, or land the commit with an empty body (a failed read leaves the file empty), for good. With `--release-as`, it ends the body with a blank line and `Release-As: X.Y.Z`. Never use `--squash` or `--rebase` unless the user asks after you've told them what it does: the branch's commits don't reach `main` as they are.

### Deleting the branch here

The branch's commits are on `main` once it's pulled, so delete it with `git branch -d <branch>`, not `-D`. If git refuses, something was committed after the merged head: report it and keep the branch.
