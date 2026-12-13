---
name: summarize-and-test
description: Summarize the changes on the current branch or a pull request that isn't a Beads wave, check them against the code, walk the user through manual testing one step at a time, then fix what failed in the same session and re-test it. Use when the user runs /iwol:summarize-and-test, or asks to "summarize and test this", "walk me through testing this branch", "manually test this PR", or wants a brief recap plus guided manual verification of work done without beads. For a Beads epic or wave, use /iwol:beads-summarize-and-test instead.
---

# Summarize and Test

Recap what a branch or PR changes, confirm it against the code, then walk the user through a manual test one step at a time, with concrete URLs. When testing ends, fix what failed and re-test it. Brevity is the point: this is a wrap-up tool, not a report.

It's the counterpart of `/iwol:beads-summarize-and-test` for work that isn't a Beads wave: changes made in a session, on a branch, or in a PR. Run it before `/iwol:ship`, or while the PR is a draft.

Read `.claude/iwol-config.md` first. It holds everything specific to this repository: check commands, generated files, local services, files to leave alone and the PR rules. If it's missing, stop and ask the user to run `/iwol:setup`, which creates it, giving the command in a `text` block. In these steps, `main` means the base branch the config names, and `origin/main` means that branch on `origin`.

## Step 0 — Find what to test

- **A PR number or URL in the args:** test that PR. The test runs this checkout's code, so its branch has to be the one checked out. If `git branch --show-current` isn't the PR's `headRefName` (`gh pr view <PR> --json headRefName,isDraft`), offer `gh pr checkout <PR>` when `git status --short` shows no changes to tracked files; otherwise stop and tell the user which branch to switch to. If `git worktree list` shows the branch checked out in another folder, such as a worktree `/iwol:implement` made, move there instead, as *Entering one* in `../implement/worktrees.md` says: git checks a branch out in only one worktree, and an earlier session's uncommitted fixes are there. *Entering one* stops and tells the user to run this skill from that folder when it isn't under `.claude/worktrees/`.
- **No args:** test the current branch: everything it changes against `origin/main`, committed or not. If it's `main` with nothing changed, say there's nothing to test and stop. If the branch has an open PR (`gh pr view --json number,isDraft`), that's the PR this skill saves a split plan on.
- **A Beads epic or bead ID:** that's `/iwol:beads-summarize-and-test`. Say so and stop.

If the PR is ready rather than a draft, say in one line that `/iwol:ship` merges a ready PR once its review is clean, which could happen mid-test, and that `gh pr ready <PR> --undo` makes it a draft while testing.

## Step 1 — Gather the changes

- Run `git fetch origin main`. The committed changes are `git log --oneline origin/main..HEAD` and `git diff origin/main...HEAD`; the uncommitted ones are `git diff HEAD` and the untracked files, one by one, in `git status --short --untracked-files=all`, apart from those at or under a path the config's Files to leave alone section lists.
- What the change is meant to do comes from the PR's title and description, the commit messages, and this conversation when this session made the changes.
- Group the changes into a few units the user would recognise: a feature, a fix, a refactor.

Then look on the PR, if there is one, for its latest comment starting `Manual test plan` (see *Saving the plan*). If that plan has steps `not run`, an earlier session split the test into groups, and this session carries on with it. Skip Steps 2 and 3 for the changes the plan already covers, and go to *Continuing a split test*.

## Step 2 — Check the claims against the code

What the PR description, the commit messages or this conversation say happened isn't proof; the code is. For each unit, confirm the change is really there (`git diff`, `Read` the current file, committed and uncommitted). Note anything described but missing, done differently from how it's described, or reverted since, and any change nothing describes. Don't re-run full test suites here unless something looks contradictory.

Each mismatch is a finding (see *Recording findings*), with no test step. Keep this step internal: don't show diffs or file lists.

## Step 3 — Give a brief summary

Read `test-session.md` in this skill's folder, and give the summary its *The summary* section describes, one line per unit from Step 1.

## Step 4 — Test one step at a time

Before showing anything, silently plan the manual test steps covering every unit's user-observable behaviour. Units with nothing to see on screen (docs, tests, internal changes) get no step: check them yourself where you can. Write, split and run the steps by `test-steps.md` in this skill's folder: how each step reads, groups of about 10 steps with one group per session (more only if the user asks, as *One group per session* in `test-session.md` says), and one step per message. Read it before planning.

A plan split into groups needs a PR to be saved on, so the next session can pick it up. With no PR, don't split, whatever *Keep each session's test short* in `test-steps.md` says about long plans: run the whole plan in this session, and tell the user before step 1 how long it is.

### Recording findings

Keep the findings in this session, as a numbered list, until testing ends: the step, what it expected, what the user saw, and where (screen and URL, or `file:line` if known). Don't fix anything yet, even if it looks quick: a fix mid-test changes what the later steps test. If the user wants it fixed right away, say it'll be fixed as soon as this session's steps are done, or offer to end testing there.

### Saving the plan

Save the plan only when it's split into groups and the branch has a PR. Post it as one PR comment before sending the first step, with every step `not run`:

```
gh pr comment <PR> --body-file <file>
```

Then update that same comment whenever this session's testing ends (after its group's last step, or when the user stops), and again after *Fix and re-test*. Find it, the PR's latest plan comment, with `gh api --paginate repos/{owner}/{repo}/issues/<PR>/comments --jq '.[] | select(.body | startswith("Manual test plan")) | .id' | tail -n 1` (comments come oldest first), and edit it with `gh api -X PATCH repos/{owner}/{repo}/issues/comments/<id> -F body=@<file>`.

The comment holds:

```
Manual test plan (<date>)
Group <g> of <G> — <title>
Step <step> — <title>: start <URL, or device and screen or deep link>; setup <what you did first, such as the SQL you ran, or "none">; <action>; <expected> — <result>
…
Covers uncommitted: <file>@<blob>, …
Head: <sha>
```

- A `Group` line comes before each group's steps, and `<step>` is numbered as `test-steps.md` says.
- `<result>` is `pass`, `fail: <what the user saw>`, `fail: <what the user saw>; fix tried in <files>`, `fixed in <files>, re-test pass`, `blocked` or `not run`, where `<files>` lists the files the fix changed.
- `Head:` is the commit the plan was made from.
- `Covers uncommitted:` holds what the plan covers beyond `Head:`: the uncommitted and untracked files it was made from, and the files its fixes changed; it's `none` when there are none. Each file's `<blob>` is what `git hash-object -w <file>` prints when the plan is saved after planning from that file or fixing it (`-w` keeps the blob, so a later session can diff against it), or `deleted` for a file that's gone, and replaces the file's earlier blob. No other save changes a blob, so a change nothing planned from or fixed stays uncovered.
- Never start a line of the comment with `/review`: that requests a review.

## Step 5 — Fix and re-test

When this session's steps are done, or the user stops early:

1. List the findings, one line each. With none, go to the close.
2. Offer to fix them now, in this session. On the user's yes, fix them, then run the narrowest checks that cover what you changed, per the config's Checks section. If the user declines, leave the findings listed (and in the saved plan) and go to the close.
3. Re-test: send each failed step again, and each step it blocked, one at a time, checked against the code as it now is. Never send a re-test as a title alone or as a question card: write each step out in full by `test-steps.md`, ending with its closing line. Label it with its place in the re-test and the plan's own step number, such as `Re-test 1 of 3 — Step 2.3 — <title>`. Before its numbered list, one line on why it's back: `Failed last time: <the finding's one-line summary>.`, from this session's list of findings, or `Not run before.` for a step that was blocked. A step that still fails is a finding again. Offer another fix, but after two tries at the same step, stop and leave it with the user.
4. Update the saved plan, if there is one, with the new blob of each file the fixes changed in `Covers uncommitted:`.

Don't commit or push. The fixes stay in the working tree for `/iwol:ship`, which commits them, or adds them to the PR when the user says so.

Then close as *The close* in `test-session.md` says, adding what was fixed and re-tested. While groups remain, the next group's new session starts in this folder, since the branch is checked out here and any fixes are uncommitted here: give its path, from `git rev-parse --show-toplevel`, in the lead-in. The block holds the command with the real PR, or without one when this run tested the folder:

```text
/iwol:summarize-and-test <PR>
```

Otherwise the block holds the command that commits the work and opens the PR or pushes to it:

```text
/iwol:ship
```

### Continuing a split test

When the PR's plan still has steps `not run`, carry on with it as *Continuing a split test* in `test-session.md` says. Its first step, finding the changes the plan doesn't cover, is a script here:

```bash
bash <this skill's folder>/scripts/changes-since-plan.sh <PR> --leave-alone <path>
```

Give one `--leave-alone` per path the config's Files to leave alone section lists. `git diff` from the plan's `Head:` alone can't tell the uncommitted work the plan was made from apart from work done since, so the script also checks each file against the blob `Covers uncommitted:` gives it. It prints one line per file, saying why where it matters, then every change that isn't covered:

- `covered`: nothing in it is new.
- `new`: its whole change, as shown, is new.
- `changed`: only the change since the plan's blob, as shown, is new.
- `check`: there's no blob to compare with, as in a plan saved before blobs or once git has pruned one. Compare its diff from `Head:`, as shown, with the plan's steps, and treat what no step covers as new.
- `nothing new`, its last line when every file is covered: there are no steps to add.

If it exits non-zero, tell the user the reason its last line gives, rather than guess what's new.

Before saving the plan again, set `Head:` to the commit the script prints after `now`, and give each file with new changes its current blob in `Covers uncommitted:` (`git hash-object -w <file>`, or `deleted`).

Then run the first group with steps `not run`, starting from the first of them. Do each step's recorded setup again, and anything the group's earlier steps set up, yourself where you can. The session's opening line, on what the earlier groups found, also says what they fixed.

## Non-goals

- Don't test a Beads epic or wave: that's `/iwol:beads-summarize-and-test`.
- Don't fix anything until this session's steps are done.
- Don't commit or push, and don't open or merge a PR. That's `/iwol:ship`.
