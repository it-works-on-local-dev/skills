---
name: beads-ship
description: Take a tested Beads wave to merged pull requests, one PR per bead, and close the wave's sub-epic once they have all merged. Each run reads the wave's state afresh and moves its PRs on — opening them, triaging review comments and CI failures with the user, sending fixes through beads-implement, answering every review thread, and merging on the user's yes. Use after /iwol:beads-summarize-and-test, or when the user runs /iwol:beads-ship <sub-epic-id> or says things like "open the PRs for this wave", "handle the review", "address the review comments", "ship the wave", "is the wave ready to merge", or "merge the wave". Always use this skill for a wave's PRs — do not open, fix, or merge them ad hoc. For a pull request that isn't part of a Beads wave, use /iwol:ship instead.
argument-hint: '<sub-epic-id> [claude|codex|antigravity] [model] [effort] [sub|api]'
---

# Beads Ship

Take one tested wave from the local wave branch to merged pull requests, then close the wave. Each bead gets its own PR, because small PRs get thorough reviews. Wave-sized PRs of tens of thousands of lines have needed four to six review rounds each, because no single review covered them. A wave is finished only when every bead's PR, and the wave's refresh PR if it needs one (see *Branches*), has merged and its sub-epic is closed.

Each run moves the wave's PRs forward, watches what is still pending, then offers the next run, in this session or a new one (see *Ending a run*). Every run rebuilds its picture from git, GitHub and `bd`, so it never needs an earlier session's conversation, or what this session remembers of an earlier run. A new session still pays once a session has filled up: a review round should start from a small context, not from the 300k–600k tokens an implementation or testing session ends with.

Read `.claude/iwol-config.md` first. It holds everything specific to this repository: check commands, generated files, local services, files to leave alone, the PR reviewer and how it signals, CI, and merge rules. If it's missing, stop and ask the user to run `/iwol:setup`, which creates it, giving the command in a `text` block. Its CI section names the workflow and its gating jobs, where they run (`Runs on:`, `hosted` or `self-hosted:` with how to tell a queued job is waiting for one of the repository's own runners) and where recovering a stuck run is documented (`Recovering a stuck run:`), or says `CI: none` when no workflow runs on PRs. Under `CI: none` there's no CI to read or wait for: Step 1 reads none, *Stage — Triage* collects no failing checks, *Stage — Merge*'s CI condition doesn't apply, and closing the wave skips its CI read and says so in its report. Its Git and GitHub section says how PRs merge (`Merge method: merge` or `Merge method: squash`) and how they're titled (`PR title format: free` or `PR title format: conventional commit`). If either line is missing, as in a config written before they existed, stop and ask the user to run `/iwol:setup` to add it, giving the command in a `text` block. Don't assume a method or a format. Below, "the reviewer" means the review bot the config names. In these steps, `main` means the base branch the config names (its `Base branch:` line), and `origin/main` means that branch on `origin`; the scripts take it as `--base`.

Two rules define the role. First, **you write no implementation code, and dispatch sub-agents only through beads-implement's fix mode.** Every fix is made by the new sub-agents fix mode dispatches, which this session runs (*Stage — Fix round*). Your own job is committing, splitting, pushing, triage, replies, review requests, merging and closing. Second, **nothing merges without the user's explicit yes in the current run.** A yes given in an earlier run, in this session or another, doesn't carry over, and auto-merge is never turned on, as the config's `Auto-merge: never` says too. The one exception to the yes is a run `/iwol:beads-run` started in *Unattended mode* (below), in a repository whose config allows it: there the config's own conditions stand in for it.

The files next to this one are read only when a step below says so. The scripts are in `scripts/` next to this file; run each as one Bash call, `bash <this skill's folder>/scripts/<name>.sh …`, and `--help` prints its usage. `<ship>` below is `../ship` from this skill's folder: its `review-loop.md`, `merge.md` and `worktree-cleanup.md`, and the scripts in `<ship>/scripts/`, serve this skill too. Where they differ between the two skills, this one is the skill that reads once. The config's Review section describes the reviewer either in a full form, whose own lines are its signals, or, for the shared review workflow, as a few facts; *Where the signals come from* in `<ship>/review-loop.md` says which applies, and "the `Clean:` signal" and the like below mean what that section says.

## The state this skill writes

Every piece of `bd` state the beads skills share is defined once in `state-formats.md`, next to this file; for a form or field this table doesn't spell out, read only the section it names. Every `Finding` this skill writes carries the full `Re-test:` line *`Finding`* defines: each covering step's line from the latest `Manual test plan`, without its bead list and result, or `none`, because the fix's worker sees only the bead. Comments are never edited (a change of state is a new comment), bead descriptions are never edited at all, and a comment of more than one line goes in from a file outside the worktree: `bd comments add <id> -f <file>`. A finding is **open** until a later comment on its bead starts `Resolved`, `Deferred` or `Declined` and its id (*Open findings*).

| Form | On | Written when | Section |
| --- | --- | --- | --- |
| `Ship session <n>` | sub-epic | a run starts (Step 0) | *`Ship session`* |
| external ref `gh-<n>` | bead | its PR opens, or is found unrecorded | *External ref* |
| `Finding [<source>]: <summary>` and five more lines | bead | a triage Fix item, a failed re-test, a red `main` (`ci-failures.md`), a repair bead's cause, each part of a split finding (`shared-causes.md`) | *`Finding`* |
| `Deferred <finding id>: to <bead-id>, <reason>` | bead | the owner agrees to defer it | *`Resolved`, `Deferred` and `Declined`* |
| `Declined <finding id>: <reason>` | bead | the owner agrees to decline it | the same |
| `Deferred <finding id>: split into <finding id>, …` | the original finding's bead | the owner agrees to fix it in two beads' PRs (`shared-causes.md`) | the same |
| `Deferred from <origin>: <what to change and why>` | the bead it goes to | a deferral | *`Deferred from`* |
| `Waits for <bead-id>: <why>` | the dependent bead | its PR needs another bead's PR merged first | *`Waits for`* |
| `Merged in PR #<n> as <merge sha>` | bead | its PR merges | *`Merged in PR`* |
| `Review retried on PR #<n> at <head sha>` | bead, or the sub-epic for the refresh PR | a review is retried | *`Review retried`* |
| `Re-test needed after <sha>: steps <step>, …` | sub-epic | a fix round touches test steps | *`Re-test needed`* |
| `Re-tested <date>: steps <step>, … pass`, and a line below it for each step the session ran itself and passed in an attended re-test | sub-epic | re-tested steps pass | *`Re-tested`* |
| `Files: <path>, …` | repair bead | it's created | *`Files:`* |
| `Refresh PR #<n>` and the other refresh comments | sub-epic | the wave's refresh PR (`generated-once-per-wave.md`) | *Refresh comments* |
| `Needs a person [run <n>]: …` and the other unattended-run comments | bead or sub-epic | only in *Unattended mode* | *Comments an unattended run adds* |

## Branches

- **Wave branch** `feature/<sub-epic-id>-<title>`: local only, **never pushed**. beads-implement creates it, and it holds the whole wave, tested together. Every code change lands here first: the original work and every fix round. Every check and re-test runs here.
- **Bead branches** `feature/<bead-id>-<title>`: one for each bead that changed files. Each is cut from `main` and pushed, and gets one PR against `main`. It carries only that bead's files, copied from the wave branch; two beads never share a PR.
- **Names.** How `<title>` is made from a title, and how branches and worktrees are named, is in *Branch and worktree names* in `../beads-implement/SKILL.md`; read that section before you create a bead branch. Find branches by ID, never by working out the title again, since a title can change after its branch exists: the wave branch is `git branch --list 'feature/<sub-epic-id>-*'`, which doesn't match its beads' branches, and a bead branch is its PR's `headRefName`. The refresh branch, below, is `chore/<sub-epic-id>-refresh-generated-files`, which the wave branch's pattern doesn't match either.
- **Beads stand alone.** Beads in a wave don't depend on each other and don't share files, so each bead branch works on `main` by itself. CI on its PR checks exactly that.
- **Who owns which file:** each bead's `Files:` comments, written by beads-implement, list the files it owns. Only beads whose PRs haven't merged own files; once a bead's PR merges, its files are on `main` and a later bead, such as a repair bead, can take them over. Two cases need special handling:
  - **Generated files**, marked `(generated)` and listed in the config. Never copy them. The config's Ships column says where each one goes:
    - `with each bead PR`, or no Ships value: rebuild it on the bead branch after copying its other files, with the config's rebuild command. Back on the wave branch, restore its state with the config's restore command for each file you rebuilt.
    - `once per wave`: left off bead branches and shipped by one **refresh branch** and PR, cut from `main` once every bead's PR has merged, so the bead PRs never conflict over them; a wave with only one bead PR lets that PR carry them instead. When the config has any such row, read `generated-once-per-wave.md`, next to this file, at the start of the run: it adds to the branch rules, Step 1, opening and merging the PRs and closing the wave, and holds *Stage — Refresh PR*.
  - **A file listed by two beads**, usually a doc. Give each bead branch only its own hunks, using the beads' descriptions to tell whose is whose. Ask the user if a hunk is unclear.
- **Run every session for a wave in the worktree that holds the wave branch**, `.claude/worktrees/<sub-epic-id>-<title>`, where beads-implement checks it out. Git lets a branch be checked out in only one worktree, so a session elsewhere can't switch to it. Once the sub-epic resolves, enter that worktree as *Entering one* in `../implement/worktrees.md` says, unless this session is already there. A wave started before waves had their own worktrees may be in the main checkout; *Entering one* then stops and tells the user to run from there.
- **Fetch first.** Whenever a step uses `origin/main` (merging it, branching from it or comparing with it), run `git fetch origin` immediately before, so it isn't stale.
- **Keep the wave branch current.** After any bead PR merges, and before copying files from the wave branch onto any bead branch, merge `origin/main` into the wave branch. Copying a whole file from a stale wave branch would quietly undo changes `main` made to it since. If the merge brings in changes to any of the wave's files, rebuild generated files and re-run the config's checks before copying anything. If a bead branch has commits that didn't come from the wave branch (pushed by hand), merge them into the wave branch before changing anything. **If merging `origin/main` into the wave branch conflicts**, wherever this skill does it and under either merge method, stop and read `wave-branch-conflicts.md`, next to this file, before resolving anything: some conflicts there mean part of the wave never reached its PR.

## Step 0 — Require the sub-epic ID (hard stop)

If no bead ID is in the conversation or the command args, stop and ask for it. Don't guess from the branch name or recent PRs.

- **Sub-epic** (a wave) — the normal case.
- **Epic** — stop, list its sub-epics with their status, and ask which wave.
- **Leaf bead** — stop. Runs cover a whole wave; ask for the sub-epic ID.
- **Doesn't resolve** — say so and stop.

If the args end with `unattended`, read **Unattended mode** below before going any further: it says whether the mode is on, and what changes when it is. Leave the word out of the ID.

The words after the ID in the args, leaving out a last `unattended`, are this run's review options (*Requested review options* in *Review requests*) only when every one of them is a word a `/review` line takes: an engine, a model, an effort or a credential, as in `<sub-epic id> antigravity` or `<sub-epic id> codex high`. Otherwise they're a request in words, even if one of them is also an option (`<sub-epic id> address the codex review comments`), and set a reviewer only when they ask for one in so many words (`<sub-epic id> use Antigravity for the reviews`).

Once it resolves to a sub-epic, name the session `[<sub-epic id>] ship-<n>`, where `<n>` numbers this run among the wave's `beads-ship` runs. Count the sub-epic's comments that start `Ship session ` (`bd comments <sub-epic-id> --json`): `<n>` is one more. Add `bd comments add <sub-epic-id> "Ship session <n>"`, so the next run counts this one, even where the session can't be renamed. Rename it with the Claude desktop app's session-title tool (`set_session_title` with the session `self`; load it with ToolSearch if it's deferred). Where there's no such tool, as in the CLI, skip the rename without mentioning it. If the app asks the user to approve the new title, because they named the session themselves, leave it to them. Every run does this, however it starts: in a new session or in one that already ran it, by the command, by a request like those in this skill's description, or by a `here` reply (see *Ending a run*). So the comments count the wave's real runs, and a session's title shows its latest run. The typed command or a `here` reply always starts a new run, stopping any watch still running from the last one. A request in words starts one only while no run is in progress. An answer to the current run's own questions, such as the go-ahead to fix findings or the yes to merge, belongs to that run, and so does reading this skill again mid-run, as after the session's context is summarised: neither adds a comment.

Then move into the wave branch's worktree (see *Branches*), before reading any state from git. If the wave branch is already gone, as after a clean-up that stopped partway, enter the wave's worktree if `git worktree list` still shows `.claude/worktrees/<sub-epic-id>-<title>` (match it by `<sub-epic-id>-`), so the clean-up removes it as this session's own. If neither is there, stay where you are.

## Step 1 — Read the state

Gather everything fresh. Run `git fetch origin --prune`, which also drops the remote-tracking refs of branches GitHub has deleted, then read the whole wave in one call, with the values the config gives:

```
bash <this skill's folder>/scripts/wave-state.sh --base <base branch> --bot '<bot>' --workflow <workflow file> --gating <job> [--gating <job> …] [--once-per-wave <file> …] <sub-epic-id>
```

- `--base`: the `Base branch:` line.
- `--bot`: the reviewer's REST login from the `Reviewer:` line; leave it out under `Reviewer: none`. Add the reviewer's own options as *Reading the review's state* in `<ship>/review-loop.md` says for `review-status.sh`, which this script runs on each open PR: `--picker` when the stub has a picker job, or `--request-runs <stub file>` with run names (in the facts form, the `Picker job:` and `Run names:` facts); `--checks '<regex>'`, with the regex given there, when the review job isn't named `Reviewer` (the `Reviewer:` line then says "Its job is named `<job name>`, in the workflow `<workflow name>`") or the picker job isn't named `Runner`; and `--marker` for a marker other than `Reviewed head: `. For a reviewer other than the shared review workflow, add `--raw`; `--marker` only when the `Counting review rounds:` signal counts comments with a marker line; and `--request-prefix '<text>'` when its `Requesting a review:` signal doesn't start a request with `/review`. For one that reviews every push by itself, add `--every-push`.
- `--workflow` and `--gating`: the CI section's workflow file and each gating job it names; `--no-ci` in their place under `CI: none`.
- `--once-per-wave`: each file the Generated files table ships once per wave.

If it exits non-zero, its message says which read failed: run it once more, and if it fails again, tell the user, with the message. A failed read on one PR doesn't stop it: that PR gets a `read-failed` line and the rest are read; read that PR again with `wave-state.sh --pr <n>`, and if that fails too, tell the user and leave that PR out of this run.

It needs `python3` to read `bd`'s JSON. If it stops because python3 is missing, ask the user to install it (on macOS, `xcode-select --install` brings it); until then, gather the `bd` lines `--help` lists by hand with `bd show`, `bd children` and `bd comments <id> --json`, and each PR's lines with `wave-state.sh --pr <n>`, which doesn't need python3.

It reads the sub-epic and its beads with their statuses, comments and files, the latest test plan, the wave branch and this checkout, and, for each bead's PR (from its `gh-<n>` ref) and the refresh PR, the PR's state, head and whether it conflicts with `main`, its CI, its review threads and other feedback still unanswered, its latest review request and its review round. It applies the open-finding rule and works out the re-test list. `--help` lists every line it prints. Act on these lines before the list below:

- **`pr-unrecorded`:** an earlier run opened the bead's PR but didn't record it. Record it: `bd update <bead-id> --external-ref gh-<n>`.
- **`merged-unrecorded`:** a run stopped after the merge, or someone merged it on GitHub. Add the `Merged in PR` comment as *Stage — Merge* would, with the merge sha the line gives; *Stage — Merge* and *Stage — Sync with main* read the commit from that comment.
- **`closed-unmerged`:** the PR was closed without merging. Ask the user whether to reopen it (`gh pr reopen <n>`) or open a replacement from the same branch, then record the PR you end up with.
- **`test-plan none`:** testing was skipped. Warn the user and ask whether to go on before opening any PRs. **`group-left`:** the test was split into groups and these have no step run yet, so testing isn't finished: name the groups left, suggest finishing them with `/iwol:beads-summarize-and-test <sub-epic-id>` first, giving the command in a `text` block with the real id, and ask whether to go on.
- **`retest`:** the **re-test list**, each step with why it's back and its current result. It's the steps named in `Re-test needed` comments, plus steps the test plan marks `blocked` or `not run`, less any a later `Re-tested` comment covers. Once this run adds a `Re-test needed`, `Re-tested` or manual-test `Finding` comment, the list is stale: read it again with `wave-state.sh --bd-only <sub-epic-id>`, which reads only `bd` and takes seconds.
- **`step`:** each step of the latest test plan, written the way a `Finding`'s `Re-test:` line takes it.
- **`review`:** the reviewer's state on each open PR, from `review-status.sh`. Its `round` line says where the PR's latest round stands, as *Reading the review's state* in `<ship>/review-loop.md` explains, including the summaries it can't sort for you (`unknown`, `unknown-head`), which you read; a round that ended any other way than in a summary is *Review requests*' to handle. With `--raw`, the lines list the bot's comments (with their text), reviews and reactions instead, and `round activity` means it did something since the round's start: sort that by the reviewer's signals. Its `rounds` line is the PR's **review round**, the rounds the reviewer has finished on it, counted as *Counting rounds* there says, never by GitHub's review count. With `--raw` and no marker there's no `rounds` line: count the rounds from the `bot-comment` and `bot-review` lines, every comment and review of the bot's, the way the `Counting review rounds:` signal says. A PR's "<n>th summary" below means its <n>th round counted this way.
- **`ci` and `check`:** CI on each head, read once (never with `--watch`). `ci` sums up the gating jobs: `passed`, `failed`, `queued`, `pending` (`not-started` while no run has started within 10 minutes of the push), or `none`. **`none`** means no gating job is listed 10 minutes after the head was pushed and the workflow has no run for the head: it skipped the PR, as a `paths` filter may for a docs-only bead or the refresh PR, and no run is coming. A run that finished with a gating job still unlisted, as a `startup_failure` from a broken workflow file does, counts as its conclusion, `passed` only for `success`. A gating job still `queued`, or one that failed, is handled as `ci-failures.md`, next to this file, says: read it when either shows up.
- **`pushed`:** the latest of the head commit's date and the PR's last force-push, which starts the 10-minute CI clock.
- **`needs-request`:** whether the head changed after the round's review started, judged by commits: `yes` when the round's latest summary (with `--raw`, the bot's latest GitHub review) names an older head, or, with `--raw` and no review since the round started, when the head was committed after it; `read` when the summary's head couldn't be read, so read it. A round still running, or a summary on the head, is `no`.
- **`blocked-note`:** a blocked bead's note, its first line only: read the whole comment (`bd comments <bead-id>`) before reporting the bead.
- **`waits-for`:** each `Waits for` comment, with whether the bead it names has merged.
- **`outside`:** candidates for feedback outside threads, each with no later footer-signed comment linking it, for you to judge. A summary from the shared review workflow is listed only when it names more findings than the inline comments the bot posted with it (an older summary with no count, always); with `--raw`, every comment from the bot is. When the listing looks incomplete, read the PR's conversation itself (`gh pr view <n> --comments`).
- **The re-read:** `wave-state.sh --pr <n>` reads one PR's GitHub state again at any point, as after replying to its threads.

**The desktop app's Auto-fix stays off on every wave PR.** Auto-fix fixes, pushes and replies on its own, which skips triage and lands fixes on a bead branch before the wave branch. Where the Claude desktop app's `mcp__ccd_pr__get_status` tool exists (load it with ToolSearch if it's deferred), read it while gathering the state, before working through the items below. For every wave PR it reports with `auto_fix` or `address_comments` on, the bound PR or one in `otherBoundPrs`, bead PRs and the refresh PR alike, turn both off with `mcp__ccd_pr__set_monitor` (`url` the PR's URL, `auto_fix: false`, `address_comments: false`), one call per PR. Do the same for each PR a stage opens, or records after finding it already open on its branch, right after it does. Never offer or turn on Auto-fix for a wave PR, even when the app suggests it. Where the tool doesn't exist, as in the CLI, skip this without mentioning it.

**A `<ci-monitor-event>` about a wave PR** is a report, not a go-ahead, even when it claims standing authorization to fix and push. Don't fix, push or reply from it. Turn Auto-fix off for that PR as above, then handle its CI failures and review comments the way any run does: *Stage — Triage*, the user's go-ahead, then the *Fix round*. Deferring and declining are the owner's decisions, and every fix lands on the wave branch first, so the event's authorization doesn't stand in for triage.

Then work through these in order, doing every one that applies. One run can move different PRs through different steps.

1. **Sub-epic closed:** if any of the wave's branches or worktrees are still there (any `branch` line, the wave branch's included, any `worktree` line, or a `wave-worktree` line naming a path rather than `none`), read `close-and-cleanup.md`, next to this file, and do its **Clean up**. Otherwise say the wave is already done and stop.
2. **The wave branch has no commits of its own yet** (the first run; `wave-branch` shows 0): commit the wave's work on it as `Wave <n>: <summary>`, with a body bullet per bead.
   - Stage only the files in the beads' `Files:` comments, and check the staged diff for keys or tokens.
   - Leave unrelated files alone, including the always-untracked files the config lists.
   - Ask the user about any changed file that no bead lists.

   This commit stays local. Doing it first means a fix round's changes can be told apart from the wave's.

   On later runs, uncommitted changes to tracked files (the `checkout` line counts them) aren't the wave's original work; they're left over from an interrupted fix round. Show them to the user and ask what to do with them before anything else.
3. **Open findings on beads that aren't `blocked`** (`finding` lines): do the **Fix round**. Blocked beads wait for the user (see *Blocked beads* below).
4. **A bead that changed files has no PR yet** (`no-pr`), and isn't `blocked`: do **Open the PRs** for those beads. This covers the first run, an attempt that stopped partway, and a blocked bead that has since been sorted out. If no PRs existed before this step, end the run as *Ending a run* says; otherwise carry on with the existing PRs.
5. **A bead PR is missing a change the wave branch has** (`missing-change`). The script compares `origin/<bead-branch>` with the wave branch for the bead's own files, leaving out generated files. For a file shared by hunk (`hunk-check`), check instead that the bead branch has each of this bead's hunks exactly as the wave branch has them. Any difference means a fix never reached the PR, for example because a push failed after fix mode had already closed the bead. Do the per-bead part of **Fix round** step 6 for it: copy, rebuild the generated files that ship with each bead PR, commit, push, and request a review.
6. **A PR conflicts with `main`** (`mergeable` is `CONFLICTING`; `UNKNOWN` means GitHub is still working it out, and the script has already read it once more), **a generated file on it is stale after another bead merged** (`stale-generated`), **or its bead has a `Waits for <bead-id>` comment and the PR's branch doesn't have that bead's merge yet** (`waits-unsynced`; the bead's `Merged in PR` comment names the commit), **or the open refresh PR's branch lacks a bead's merge** (`refresh-unsynced`, as after a repair bead's PR merged): do **Sync with main** for it.
7. **A PR has a thread that is unresolved or has no outcome reply** (`thread`), **unanswered feedback outside threads** (`outside`), **or failing CI on the head:** do **Triage**, covering every such PR together. Then do the **Fix round**.
8. **A PR needs a review request:** its head changed after its round's review started (`needs-request yes`), or its latest summary is on the head and says the review was partial, triage left nothing to push to it, and nothing has been requested since that summary. Request a review, if the reviewer needs requests (see *Review requests*). For a PR whose latest request has no summary yet, *Review requests* says what to do instead.
9. **A PR is clean:** do **Merge**.
10. **Every bead's PR has merged, the config ships a generated file once per wave, the wave's refresh isn't done (`refresh-done no`), and no refresh PR is open:** do **Refresh PR**, as `generated-once-per-wave.md` says.
11. **Every bead's PR has merged, and the wave's refresh is done or the config ships no generated file once per wave:** read `close-and-cleanup.md`, next to this file, and do **Close the wave**.

Items 6–9 cover an open refresh PR too, with the differences `generated-once-per-wave.md` lists.

**Blocked beads:** if a child bead is `blocked`, report it with its comment (`blocked-note`), and any changes set aside for it (`git stash list`). Its work failed checks, so it gets no PR until the user resolves it, and the wave can't close until then. Carry on with the other beads.

End with one line per PR: its number, its bead (or "refresh"), and where it stands, for example "waiting on review", "requested, not picked up yet", "CI running", "CI queued", "CI queued behind other work", "reviewer usage limit", "waiting for <bead-id> to merge", "check broken by #<n> on main", "ready to merge" or "merged".

Then end the run as *Ending a run* says.

## Ending a run

Every run ends here: at the end of Step 1's list, or wherever a stage says to end the run. After the run's report, it either watches what is pending and offers the next run once that has settled, or offers the next run at once. The watch is the only wait in a run, and it changes nothing: no stage waits inside its work.

The exception is a wave that's done. A run that closed the sub-epic (*Stage — Close the wave* in `close-and-cleanup.md`), or found it already closed (Step 1 item 1) and finished its clean-up or had none to do, ends with that stage's report and its next step, `/iwol:beads-implement <next sub-epic id>` when there is one, with no watch and no offer: there's no next run of this skill. A clean-up that stops on an already-closed wave still ends here, and offers the next run at once.

### When to watch

Watch when the run ends with something outside pending, on any open PR of the wave, the refresh PR included:

- a review or CI run still going or not started yet: the wave's first PRs (*Stage — Open the PRs* step 7), a newly opened refresh PR, PRs a fix round or a sync pushed to, a re-run, a review "requested, not picked up yet" (under 5 minutes old), or a gating job reported as "CI queued" or "CI queued behind other work";
- in *Stage — Close the wave* (`close-and-cleanup.md`), the run that tells, when it hasn't completed or was just re-run as flaky, or `main`'s head with no run yet, landed 10 minutes ago or less.

Don't watch a state that needs the user. Report it as Step 1 says: the reviewer's usage limit, or a review that didn't finish and waits for the user's say before its retry; a withheld review; a request-failure reply; a request with no in-progress sign after 5 minutes; a check broken by another PR on `main`; a PR waiting for another bead's PR to merge; a gating job the queued-job diagnosis reported as stuck or left to the user. If nothing is left to watch, as when every pending PR is in such a state, or the run ended on a re-test (groups left, or a failed step) or on a clean-up that stopped, go straight to *The offer*.

Under `CI: none`, watch only reviews; under `Reviewer: none`, only CI; with neither, there's never a watch.

### The watch

Before starting it, say in one line what it watches (the PRs by number, or `main`'s CI run), that it stops after 30 minutes, and that the user can stop it by saying so. Then start `watch.sh`, with the config's values, as one Bash call with `run_in_background`, and give the call a `timeout` above the watch's 30 minutes (such as 2,400,000 ms) where the tool takes one, so the tool doesn't stop it first:

```
bash <this skill's folder>/scripts/watch.sh --workflow <workflow file> --gating <job> [--gating <job> …] --bot '<bot>' --pr <n>,<head>,<round start>,<request id or ->,<push time or -> [--pr …]
bash <this skill's folder>/scripts/watch.sh --base <base branch> --workflow <workflow file> --main-run <run id>
bash <this skill's folder>/scripts/watch.sh --base <base branch> --workflow <workflow file> --main-head <sha>
```

- **Each PR** gets the head this run left it on, its review round's start, the id of the request comment that started the round, and the push time, `-` for any it doesn't have:
  - **A PR this run pushed to or opened:** right after every push, note the time with `date -u +%Y-%m-%dT%H:%M:%SZ`, since a head can be much older than its push or its PR, as when *Stage — Open the PRs* reuses a branch from an attempt that stopped partway or waits while the user takes time over the titles. Its round starts at the request you posted, with the time and id you noted then (*Reading the review's state* in `<ship>/review-loop.md`); at its opening, with no request id, for a review the reviewer starts by itself (the time is the PR's `createdAt`, which `gh pr view <n> --json createdAt --jq .createdAt` prints); or, for a reviewer that reviews every push by itself, at the push time you noted, with no request id.
  - **Any other PR:** Step 1's `round-start` time, and its `request` id only when `round-start` names `request` as the source.
- **`main`**, in *Stage — Close the wave* (`close-and-cleanup.md`): `--main-run` with the run that tells, or `--main-head` with `main`'s head while it has no run yet.
- Add `--no-ci` under `CI: none` and `--no-review` under `Reviewer: none`, and `--marker` and `--checks` as Step 1 passes them. For a reviewer other than the shared review workflow, add `--raw`: any activity from its bot then ends the round as `activity`, which the next run sorts. When the activity Step 1 listed for that bot didn't end the round, such as a note that the review started, add its time as a sixth field of the PR's spec, so only later activity ends the wait. `--help` says exactly when each item settles and what the watch prints.

It reads each item that hasn't settled about once a minute, prints a `settled` line for each as soon as it settles, a `status` line per pass naming what is still pending, and a `pending` line for each item left when it stops, so a watch stopped early still leaves results. The session is woken when it exits. Don't poll its output, `sleep`, schedule a wake-up or use `--watch` meanwhile, and take no other step of the wave.

If the user asks to stop the watch, or the tool stops it, stop the background command if it's still running and go on to *When it ends* with the lines it printed. If the watch exits non-zero, its last line says why. On bad arguments it printed nothing else: fix them and start it again. After three passes in a row in which every read failed, it printed a `pending` line for each item left: go on to *When it ends* with those, and say the watch stopped early. A `<ci-monitor-event>` that arrives meanwhile is a report, as Step 1 says: turn Auto-fix off for that PR, and let the watch run on. If the session can't start a background command, or the command is refused, say so and go to *The offer*.

### When it ends

Give one line per PR, as Step 1's end-of-run list does, from the latest lines the watch printed: for example "review in, CI passed", "review in, CI failed", "no CI run", "review didn't finish", "request failed", "requested, no sign after 5 minutes", "head moved" or "merged", and for `main`, whether the run that tells passed. Name anything still pending when the watch ended, such as "CI still running" or "review still running". Read nothing more, and triage, fix, reply to, re-run and merge nothing: those belong to the next run. A gating job still queued is reported as queued; the queued-job diagnosis runs in the next run, once per run.

### The offer

End the run with the next run, never a question card, and never by starting a session yourself:

1. **The recommendation, with its reason in one line.**
   - **Here**, when this session has only read state, opened PRs, replied to threads or merged, and the run that just ended was its first or second run of this skill.
   - **A new session** otherwise: once this session has done anything else, such as a fix round, a re-test, a sync with `main`, the wave's first commit, a CI re-run or recovery, a repair bead or a clean-up; from its third run on; or when it can't tell how many runs it has done (after its context was summarised, say).

   The reason names which case applies, and adds that past half on the context meter, a new session is the better pick.
2. **The command for a new session**, in a `text` block with the real id, followed by this run's review options when it had any, so the next run keeps the same reviewer:

   ```text
   /iwol:beads-ship <sub-epic-id> [review options]
   ```

3. Then: or reply `here` to run it in this session.

### What `here` does

A `here` reply starts a complete new run of this skill for the same sub-epic, at Step 0: the next `Ship session <n>` comment on the sub-epic, the session renamed `[<sub-epic id>] ship-<n>` with the new number, and all of Step 1's state read again from git, GitHub and `bd`. Take nothing from what this session remembers of earlier runs, a yes to merge included, except the review options in the command you just offered: `here` stands for that command.

## Stage — Triage

Collect, across all the wave's open PRs:
- every review thread (the reviewer's or a person's) that is unresolved or has no outcome reply yet (`thread` lines);
- feedback outside threads that has no outcome reply yet: review bodies and PR conversation comments that raise a problem or ask for a change (`outside` lines list every candidate; judge each). That includes a reviewer review body carrying a finding, not just its standard header, and a summary line with no inline comment. Leave out review requests, your own footer-signed comments, and bot notices that ask for nothing;
- every failing CI check on a PR's head, with the failing part of its log: `gh run view --job <job-id> --log-failed`, the job id being the number after `/job/` in its `check` line's link (none under `CI: none`). Leave out a check that a `Waits for` comment on the PR's bead covers while the PR of the bead it names hasn't merged (its `waits-for` line says `unmerged`). Before sorting a failing check, read `ci-failures.md`, next to this file: it says how to tell a flaky run and a break another PR put on `main` from the wave's own failure.

For each item, check it against the actual code and against the review rules the config names. Note the reviewer's priority label, if it gives one. Also note whether the problem existed before the fixes or was introduced by one; the review rules may ask the reviewer to say which on re-reviews. The bead an item belongs to is the bead whose PR it's on; an item on the refresh PR belongs to no bead, and `generated-once-per-wave.md` says how to sort it. Look across the PRs too: the same symptom on several of them, or a cause an item names in a file outside its bead's files, may be one shared cause, which `shared-causes.md`, next to this file, says how to spot and handle; read it when you see either. Sort each item:

- **Fix** — valid, in this bead's scope, and fixable within this bead's own files (its `Files:` comments, plus new files). If the fix would need another bead's file, or would make this bead's code depend on another bead's code that isn't on `main` yet, say so in the triage. That's an undeclared dependency between sibling PRs, and the owner decides: fix it in both PRs and merge them together (*A cause in another bead's file* in `shared-causes.md` says how), defer it, or decline it. Don't send it to a fix round as an ordinary Fix.
- **Repair** — valid, but its cause is in shared code no bead owns, so a fix in this bead's files could only work around it. Group it with the other items and open findings that share the cause, and offer one repair bead for the group (`shared-causes.md`). A failing check whose cause a PR from outside the wave put on `main` goes to **Broken by another PR** first.
- **Defer** — valid, but it belongs to a later bead. Name that bead. A failing check can't go to a later bead: it blocks this PR's merge until it passes, and the later wave can't start until this one closes.
- **Decline** — not valid, or a deliberate choice (for example, something the review rules say is intentional). Give the reason. From the first round on, recommend it too for a finding that only shows up with input nobody is likely to send, such as an unusual phrasing of a command the code parses strictly on purpose: fixing one tends to bring a narrower one in the next round. Its reply gives that reason, and it's resolved `WONT_FIX`. This applies to review threads only: a failing check blocks the merge until it passes.
- **Re-run** — a failing check caused by flaky infrastructure, a timeout or a cancellation, not by the code, this bead's or `main`'s. With the user's OK, re-run the whole run (`gh run rerun <run-id>`, not `--failed`; `ci-failures.md` says why). If it fails the same way again, sort it again, as a Fix or as **Broken by another PR**. A failed review check from a reviewer that *Review requests* covers isn't one: that section handles it.
- **Broken by another PR** — a failing check whose cause is in code a PR from outside the wave changed on `main`, not in this bead's code. `ci-failures.md` says how to find that PR, whether `main` already has the fix, and what to tell the user.

**Repeats.** A thread that repeats a finding already decided on the same PR, where the code shows nothing new, goes in the list as a repeat, with a link to the earlier decision (its outcome reply) and that decision's bucket. Once the user agrees, answer and resolve it as **Repeats** under *Outcome replies* in `<ship>/review-loop.md` says. The user can still move it to another bucket.

**Round budget.** From a PR's third reviewer summary on (two fix rounds already), recommend this split:

- Fix the highest-priority issues (P1, if the reviewer uses P1–P3) and problems that earlier fixes introduced.
- Defer older, lower-priority issues to a later bead, or to a new follow-up bead.

Loops of 4–6 rounds came from fixing everything every time. The user decides, as with all triage.

**Round limit.** From a PR's 4th reviewer summary on (the first review plus 3 re-reviews), a summary that still lists findings stops that PR's loop: put none of its findings in Fix on your own. List them with your view of each, and ask the user, for each one, to proceed (a Fix, so one more review after the push), defer (to a later bead, or to a new follow-up bead), or decline. The limit applies again to every later summary. A failing check isn't one of these findings: it still blocks the merge until it passes.

Show the user the triage as one short list grouped by PR: item, priority, before or after the fixes, bucket, one-line reason. List each repair group once, after the PRs: the cause, the shared file, the items it covers on each PR, and the repair bead's labels. List each PR from outside the wave that broke a check once too: its number, title and commit, whether `main` itself is red, and the checks it fails on each PR. Wait for their go-ahead. They may move items between buckets. Deferring and declining are their decisions, not yours.

Then act on it:

- **Fix** items: add a `Finding` comment to the PR's bead, with the `Re-test:` line of each manual test step that covers it (Step 1's `step` lines), or `none`. Then do the **Fix round** in this same run.
- **Repair** items: create the repair bead and defer the items to it, replying on each thread and resolving it, as `shared-causes.md` says. The repair bead goes into the **Fix round** in this same run.
- **Defer** items: add a comment on the later bead starting `Deferred from PR #<n> review:`, written so it stands alone (what to change, why, the thread URL). With the user's OK, you can instead create a follow-up bead in a later open wave. Use `bd create --parent <that sub-epic> --no-inherit-labels` with `agent:`, `effort:` and kind labels, and check that it shares no files with that wave's beads. Then reply on the thread and resolve it.
- **Decline** items: reply on the thread and resolve it.
- **Re-run** items: re-run each one's whole run, and check the result on the next run.
- **Broken by another PR** items: do **Sync with main** on each PR whose break is already fixed on `main`. Leave the rest as they are, with no re-run, bead or comment: they wait for the fix on `main`.

If triage leaves nothing to fix on a PR, nothing is pushed there and no new review is requested. Once every thread on it has its reply and is resolved, that PR can go to **Merge** on the reviewer's existing review. The exception is a partial review: once its threads are answered, request another review even though nothing was pushed (see *Review requests*).

### Every thread gets a reply and a resolution

Each review thread on a PR ends with one reply from you that states its outcome, followed by resolving the thread with the reason that matches it: no exceptions. *Outcome replies* and *Replying and resolving* in `<ship>/review-loop.md` give the three replies (Fixed, Deferred, Declined), the reason each is resolved with, the footer every reply ends with, the PR comment that answers feedback outside threads, and `reply-and-resolve.sh`, which posts a reply and resolves its thread; read them before the first reply of a run. In this skill a Deferred reply names the bead the finding goes to: `Deferred to <bead-id>: <why it belongs there>`. When each is posted:

- **Fixed:** only once the fix is pushed to that PR. A fix that failed verification gets no reply yet, and its thread stays open.
- **Deferred** and **Declined:** as soon as the user agrees to the triage, or to deferring or declining the finding the thread became (see *Findings and their outcomes*).

After replying, read the threads again (`wave-state.sh --pr <n>`) and confirm that every one is resolved and ends with an outcome reply, and that every item of feedback outside threads has been answered. Fix any you missed before ending the run.

## Findings and their outcomes

A finding's form and sources are in *`Finding`* in `state-formats.md`, and the outcome comments, with what can't be deferred or declined and why, in *`Resolved`, `Deferred` and `Declined`* there. In this skill:

- **Deferring and declining are the owner's decisions.** With the user's agreement, add `Deferred <finding id>: to <later bead-id>, <reason>` on the finding's bead, then a comment on the later bead starting `Deferred from <bead-id>:`, written so it stands alone (what to change and why); or `Declined <finding id>: <reason>`, citing the owner's decision. If the bead was reopened only for findings that are now all resolved, deferred or declined, close it again.
- **A failing check is fixed in this wave.** A `CI, main` finding can be neither deferred nor declined: `main` is broken, and the wave can't close until it's green. A `CI, PR #<n>` finding can't be declined, nor deferred to a later wave; within the wave it can go to a repair bead or be split into per-bead findings (both in `shared-causes.md`), and either way its PR's bead gets a `Waits for <bead-id>` comment naming the bead whose PR has to merge first.
- **A finding answers an item on GitHub.** A triage **Fix** item becomes a finding whose `Context:` is the URL of the thread, review body or PR comment it came from, and that item stays unanswered until the finding's fix lands. Whenever such a finding is deferred or declined outside triage (in a fix round, or to a repair bead), also answer its item as soon as the owner agrees, as *Every thread gets a reply and a resolution* says. Bead comments alone would leave the item unanswered: the PR couldn't merge, and the next run would triage it again and could offer a second repair bead for it. Splitting a finding is the exception when the original's bead keeps a part: the item waits for that part's fix, whose finding keeps its `Context:`.

## Stage — Fix round

1. Findings that didn't come through triage (manual test, codebase check) haven't been offered for deferral yet. List them first, and let the user defer or decline any (see *Findings and their outcomes*, which also says which can't be); fix the rest. Group them for shared causes too, and offer a repair bead for each group before running fix mode, instead of sending its findings to each bead (`shared-causes.md`). A finding with a `Cause for` comment (`cause` on its `finding` line) has been through fix mode already: don't send it back there unless the owner asks. Offer the repair bead, or Triage's undeclared-dependency choice if the cause is in another bead's file.
2. On the wave branch, kept current as described in *Branches*, group the open findings by bead. Read `../beads-implement/fix-mode.md` and follow it in this session for `fix <bead-id> <bead-id> …`. It reopens each bead and sends its open findings to a **new** sub-agent, never a resumed one, which changes only what the findings need and reports causes outside its bead's files instead of working around them. It verifies everything centrally, adds a `Resolved` comment per fixed finding, updates the bead's `Files:` comment, and closes each bead that has no open findings left.
3. Handle what fix mode couldn't finish, then carry on with the beads that closed or got a new `Resolved` comment:
   - **A bead came back `blocked`:** set its partial changes aside so they don't mix with the others' (`git stash push --include-untracked -m "<bead-id> blocked fix" -- <its files, including any it created>`), and report what failed. Without `--include-untracked`, new files the fix created would stay behind.
   - **A shared cause fix mode reported:** its findings are still open and their beads still `in_progress`. Offer the owner the repair bead fix mode proposed, as `shared-causes.md` says. On a yes, create it, defer the findings to it, and run fix mode once more for just the repair bead before going on. If the owner would rather defer or decline the findings, record that as *Findings and their outcomes* says, including the answer on the thread or comment each one came from. Either way, close each bead that has nothing else open.
   - **A finding fix mode wouldn't take, or left open,** because it needs another bead's file: bring it to the user as Triage's undeclared-dependency case. If they choose to fix it in both PRs, split it as *A cause in another bead's file* in `shared-causes.md` says.
4. If any bead closed, or a bead still open got a new `Resolved` comment this round, commit on the wave branch as one commit. Stage only the files those beads' fixes changed (a bead still open has only verified fixes to commit: fix mode leaves its other findings untouched), and check the staged diff for keys or tokens. Subject: `Fix <source> findings in wave <n>: <short list>`, where `<source>` names each kind of finding the round fixed, joined with `and`, such as `review`, `CI`, `manual test` or `review and CI`.
5. Work out which manual test steps the fixes touch. Use each finding's `Re-test:` line and the beads named on each step of the `Manual test plan` comment. If any are touched, add a `Re-test needed after <sha>: steps <list>` comment on the sub-epic.
6. For each bead whose files changed that has an open PR:
   - Switch to its bead branch. If `origin/main` has moved on since the branch was cut, merge it in first, so the files you copy don't bring `main`'s newer content in as part of this PR. Then copy those files from the wave branch, and rebuild the generated files that ship with each bead PR (see *Branches*).
   - Commit with the subject `Address <source> on PR #<n>: <short list>`, where `<source>` is, for example, `second review`, `manual re-test` or `CI failure`, or, for fixes of more than one kind, each of them joined with `and`, such as `second review and CI failure`. Add a bullet per fix in the body and the session's commit attribution line. Push, and note the push time for the watch.
   - If a changed file belongs to another bead, stop and ask the user. Triage and fix mode should have caught it, and that fix would have to go into the other bead's PR too.
   - Reply `Fixed in <sha>: …` on each fixed thread and resolve it (*Every thread gets a reply and a resolution*), then confirm every thread on the PR is resolved and has its reply. The exception is a thread behind a finding still open on the bead: it gets no reply and stays unresolved until its fix lands.
   - Request a new review on each PR you pushed (see *Review requests*).

   Switch back to the wave branch and restore its state (see *Branches*).

7. Carry on with the rest of Step 1's list. Beads without a PR, such as before the first PRs open or a new repair bead, go on to **Open the PRs**. PRs this round pushed to wait for the reviewer; other PRs can still move on in this run.

## Stage — Re-test (before opening the PRs, and before merging)

If the re-test list isn't empty, run it on the wave branch, kept current, because a step can depend on more than one bead. The list covers steps the fixes touched, and steps that were blocked or not run during testing.

Never send a re-test step as a title alone or as a question card. Write it out in full.

1. Read `../summarize-and-test/test-steps.md`. It says how a step reads and how to run it, and this stage follows it.
2. Take each step's line from the latest `Manual test plan` comment (Step 1's `step` lines give it). The comment keeps only one line per step.
3. Before sending a step, do the setup its line records (`setup …`). If the step relies on something earlier steps in its group created, such as data the user added, and it's gone (for example after a database reset), recreate it first: yourself with SQL or seed data where you can, or by walking the user through those earlier steps again.
4. Check the step against the code as it now is. Fix rounds change screens, labels and flows, so take the labels from the current code, not from the plan's line.
5. Before sending the first step, in an attended run whose list has a step whose current result is a pass, read `session-run-re-test.md`, next to this file, and follow it. It offers to run the steps that passed before and haven't changed yourself, and leaves the rest to the user.
6. Send the step written out in full by `test-steps.md`, one step per message, ending with its closing line, and wait for the user's reply. Label it with its place in this run and the plan's own step number, such as `Re-test 1 of 3 — Step 2.3 — <title>`. Before its numbered list, one line on why it's back, chosen by the step's current result (its `retest` line, worked out as *A step's current result* in `state-formats.md` says). This stage records results only in comments, so the plan's mark alone can be stale.
   - A fail: `Failed last time: <that finding's one-line summary>.`
   - A pass: `Passed before; re-testing after the fix for: <the one-line summary of the finding whose fix touched it>.`
   - No result anywhere (the plan marks it `blocked` or `not run`, and no comment names it): `Not run before.`
7. If the steps left for the user run to more than about 10, split them into groups of related steps the way `test-steps.md` splits a long test, and re-test one group per run.

- All pass: add a `Re-tested <date>: steps <list> pass` comment on the sub-epic. If steps are left in other groups, end the run as *Ending a run* says, which offers the next run at once; that run re-tests the next group. Otherwise carry on.
- Any fail: add a `Finding` comment for each fail on the step's bead, its `Re-test:` the step's own line, and reopen the bead. If any steps in this run passed, also add a `Re-tested <date>: steps <list> pass` comment on the sub-epic for them, so the re-test list leaves them out until a later fix touches them. Then end the run as *Ending a run* says, which offers the next run at once; that run starts with a fix round.

## Stage — Open the PRs

1. Re-test first, if the re-test list isn't empty.
2. Make sure the wave's work is committed on the wave branch (Step 1 does this on the first run).
3. Check that the beads' files cover every file the wave branch changes compared with `origin/main`, with each file owned by exactly one bead whose PR hasn't merged. The exceptions are generated files and shared files split by hunk (see *Branches*). Ask the user about any file with no owner.
4. For each bead that changed files and has no PR yet, skipping `blocked` beads. Pick up where an earlier attempt stopped:
   - If its bead branch already exists, reuse it, and push it if it isn't on GitHub yet. Otherwise create it from an up-to-date `origin/main`, after merging `origin/main` into the wave branch (see *Branches*).
   - Before opening a PR, check for one already on the branch (`gh pr list --head <bead-branch> --state all`). If there is one, record it instead of creating another.
   - Copy in its files, or its hunks of shared files, from the wave branch, and rebuild the generated files that ship with each bead PR (see *Branches*).
   - If that changed anything, commit with the bead's title as the subject, a short body, and the commit attribution line. Push, and note the push time for the watch.
   - Open its PR against `main`:
     - Title, by the config's `PR title format`:
       - `free`: `Wave <n>: <bead title>`, where `<n>` is the wave the bead runs in. Don't derive it from the bead's ID: a bead moved between waves keeps its old ID.
       - `conventional commit`: `<type>: <summary>`, with the summary taken from the bead's title. Propose the type from the bead's task-kind label: `docs` gives `docs:`, `test-only` gives `test:`, and `code-change` gives `feat:` or `fix:`, judged from the bead's title (`fix:` when it repairs existing behaviour, otherwise `feat:`). If the bead has none of those labels, ask the user for the type. Keep any `@word` out of the title, by dropping the `@` or rewording: release-please builds the changelog from these titles and would turn it into a link to a GitHub profile. Before creating the run's first PR, list the proposed title for each bead and wait for the user to confirm or change each one. Create no PR whose title the user hasn't confirmed, and check any title they write for `@word` too.
     - Body: `Implements bead **<bead-id>** (wave <n> of <epic title>)` and what it does in a few lines. If the PR carries generated files the config ships once per wave, add the line `generated-once-per-wave.md` gives.
     - Add its acceptance criteria and how they were verified (from the bead's close reason), and the manual test results for the steps naming this bead.
     - List any findings deferred to later beads (`deferred` lines marked `later`; a deferral to one of this wave's repair beads isn't one), and end with the session's PR attribution line.
     - Only when the user asked this run for a review engine, model, effort or credential: a `/review` line just before the attribution line (*Review requests*).
   - Record the PR on the bead: `bd update <bead-id> --external-ref gh-<n>`.
5. Switch back to the wave branch and restore its state (see *Branches*).
6. Don't request reviews if the `When it reviews:` signal says the reviewer reviews new PRs by itself; otherwise request one on each new PR (see *Review requests*). Turn the desktop app's Auto-fix off on each new PR (*The desktop app's Auto-fix stays off*, in Step 1): CI failures go through triage and fix rounds, and a second fixer would push competing commits.
7. If these were the wave's first PRs, end the run as *Ending a run* says, which watches their CI and first reviews. Mention that a wave's worth of PRs means as many reviews at once, so the reviewer's usage limit may come up.

## Stage — Sync with main

A bead PR needs a sync when GitHub reports it conflicts with `main`, when another bead's merge changed a generated file it also carries, or when a bead it waits for has merged and its branch lacks that merge (Step 1 item 6).

1. Merge `origin/main` into the bead branch. Resolve conflicts: for docs, keep both beads' text; for generated files, take either side, then rebuild them with the config's commands.
2. Commit and push, noting the push time. It's a push, so request a review if the reviewer needs one (see *Review requests*).
3. Merge `origin/main` into the wave branch too, and restore its state (see *Branches*). If that conflicts, `wave-branch-conflicts.md` says what to do.

The refresh PR syncs as `generated-once-per-wave.md` says.

## Stage — Merge

A PR is ready when all of these hold:

- **The reviewer is clean on its head.** Its latest review covers the head: its summary names the PR's `headRefOid` in the marker line the `Clean:` signal describes (for the shared review workflow, `Reviewed head: <full sha>`; Step 1's `round` line then reads `summary on-head clean`, while `unknown`, as for an older summary that starts with the plain line `No issues found.`, has to be read first), or, for a reviewer whose `Clean:` signal describes no such marker, the review's `commit_id` is `headRefOid` or its clean signal came after the head commit (*Running commands* has the read). And one of two things holds:
  - That review is the config's clean signal.
  - Or, only if the `Resolved findings count as clean:` signal says so: that review doesn't request changes, and every thread it raised has an outcome reply and is resolved. This happens when triage deferred or declined everything, so nothing was pushed.

  A review that covers an older head ends that round but doesn't cover the new head; *Review requests* requests a review. A review that says it was partial isn't clean under either condition, even with no findings. A review still in progress isn't clean yet. If the config says "Reviewer: none", skip this condition.
- Every CI check on the head commit passed, or the workflow skipped the PR (`ci none`): no gating job ran on its head and none is coming. If the config says `CI: none`, skip this condition.
- Every review thread on the PR has an outcome reply and is resolved, every item of feedback outside threads has been answered, and its bead has no open findings and is closed.
- It doesn't conflict with `main`.
- Its branch has every change the wave branch has to the bead's own files (the check in Step 1, item 5).
- Its bead has no `Waits for <bead-id>` comment whose bead's PR hasn't merged, or whose merge commit (named in that bead's `Merged in PR #<n> as <sha>` comment) the PR's branch doesn't contain yet. Under `squash`, that commit is the squash commit, which a branch contains once `origin/main` has been merged into it since. Passing CI doesn't settle this: a PR can pass without its prerequisite, for example when its tests mock a runtime dependency. Step 1 item 6 syncs it once the prerequisite has merged.

Run **Re-test** first if the re-test list isn't empty, reading it again first (`wave-state.sh --bd-only`) if this run has changed it since Step 1.

Then list every ready PR and ask the user for one explicit yes to merge them. If the `Clean:` signal says the reviewer leaves no formal GitHub approval, as it can (in the facts form, `Approve: no`, or the cases *Clean* in `<ship>/shared-review-workflow.md` lists), tell them plainly that the PRs have none, along with anything else the signal notes about that.

On a yes, merge them one at a time, the way the config's `Merge method:` says and never with a rebase merge, each as `<ship>/merge.md` says. Read only what a bead PR's merge needs: *Both methods*, and the merge command from the section for that method (under `squash`, *Under `squash`* and *The unpushed-commit check*; under `merge`, *Under `merge`*, with the formats in files, `--subject-format-file` and `--body-format-file`). `merge-pr.sh` reads and checks the PR, pinned to the head you checked, and prints the `gh pr merge` command, which you run as a call of its own. Under `squash`, pass `--delete-branch` only if the config says the skill deletes branches, not if it says GitHub deletes them on merge. Delete no branch after a merge, here or on GitHub, beyond what the merge command or GitHub does by itself: the wave's branches go in the clean-up, after its check that nothing was left behind, so skip `merge.md`'s *Deleting the branch on GitHub* and *Deleting the branch here*.

- **Order:** follow the config's merge-order rule, if it has one. Others can go in any order.
- After merging a PR that carries a generated file from the config, don't merge any other PR in this run that carries the same file, even if it doesn't conflict. Its copy is stale now and may merge cleanly and still be wrong, so it goes through **Sync with main** first.
- After merging a PR, don't merge any other PR in this run whose bead has a `Waits for` comment naming the merged PR's bead. Its CI and review never ran with the prerequisite on `main`, so it goes through **Sync with main** first.
- `merge-pr.sh` checks again, just before each merge, that the PR doesn't conflict with `main`. Stop at the first one it refuses for a conflict; the next run syncs it. A PR whose head moved since you checked it isn't ready for its new head, so it waits for the next run too. Handle any other refusal as `merge.md` says.
- Record it on the bead: `bd comments add <bead-id> "Merged in PR #<n> as <merge sha>"`. `<merge sha>` is the commit the merge made on `main`: the merge commit under `merge`, the squash commit under `squash`. Either way, `gh pr view <n> --json mergeCommit --jq .mergeCommit.oid` gives it. When the config ships a generated file once per wave, `generated-once-per-wave.md` says what else a merge records, and how the refresh PR's merge is recorded.

Afterwards, merge `origin/main` into the wave branch. If every bead's PR has now merged, go straight on to Step 1's items 10 and 11 (**Refresh PR**, then **Close the wave**).

## Review requests

How to request a review, and when the reviewer reviews by itself, are the `Requesting a review:` and `When it reviews:` signals. Skip this section entirely if the config says "Reviewer: none", or the signals say the reviewer reviews every push by itself or can't be asked; then nothing ever needs a request. Otherwise read `<ship>/review-loop.md` once per run, before the first request: its opening says which of its sections an ordinary round needs. These rules say when this skill requests one, for the common case: a reviewer that reviews a PR once when it opens, and later only on request.

- **Every push to a PR's branch after the PR exists needs one request on that PR.** This covers fix rounds, syncs and any other push. Post the request after the push, and after replying to and resolving the threads it fixes, and note its time and comment id for the watch, as *Requesting a review* there says.
- **Never request a review when opening a PR** if the reviewer reviews new PRs by itself; it's already starting one.
- **Don't request again while one is pending** (`round pending`). The `In progress:` signal says how the reviewer shows a review in progress.
- **Catch missed requests.** If a PR was pushed to after its round's review started, with no review request since that push (`needs-request yes`, for example after someone pushed by hand), request one at the start of the run. A PR that hasn't changed since it opened needs none; it was reviewed then. For `needs-request read`, read the summary first.
- **A partial review** (`summary on-head partial`, or an older summary that says so in the reviewer's own words) isn't clean, even with no findings. Triage its findings as usual. If a fix round pushes to the PR, that push's request covers it. If triage leaves nothing to push, request another review once every thread from that summary has its outcome reply and is resolved, even though nothing was pushed. From the PR's 4th summary on (*Round limit*), ask the user before requesting it.
- **A round that ended without a summary** (any `round` value but a summary, `activity`, `pending` or `closed`, or, with `--raw`, activity you sorted as a failure by the reviewer's signals): read *When a review fails* in `<ship>/review-loop.md`, and do what it says for a skill that reads once. Step 1 reads each PR's latest request once, and no case waits for a review. A retry happens only where that section says, and each one is recorded with a `Review retried` comment, on the PR's bead or, for the refresh PR, on the sub-epic; Step 1's `retried` lines show those already made.
- **A request with no in-progress sign.** Under 5 minutes old (the request comment's `created_at` against now), report it as "requested, not picked up yet" and leave that PR for the next run; the watch covers it. Don't request again; the next run reads it afresh. After 5 minutes, do what `<ship>/review-loop.md` says for a skill that reads once: *When a review fails* when `review-status.sh` ended the round (`no-sign`, `request-run-failed` or `request-run-stop`), and, with no picker job, where its round stays `pending`, *Reading the review's state*: stop and tell the user, with the request comment's link, and post no further request on that PR until they say.
- **Requested review options:** only when the user asked this run for a review engine, model, effort or credential, as the optional parameter after the ID (Step 0) or in words. Every `/review` comment the run posts names them, and every PR the run opens, bead PRs and the refresh PR alike, gets a line `/review <what they asked for>` on its own just before the attribution line in its description, for the first review a reviewer starts by itself. *Review options* in `<ship>/review-loop.md` says what the `Requesting a review:` signal lets you name. Without such a request, add nothing to a request or a description.
- **A PR that changes the review workflow:** wherever these rules request a review on it, toggle the PR to draft and back instead of posting a request comment, as *A PR that changes the review workflow* in `<ship>/review-loop.md` says; a PR that conflicts with `main` goes through **Sync with main** first. Step 1 counts the PR's latest `ready_for_review` event as its request.

## Unattended mode

Only when `/iwol:beads-run` ran this skill with `unattended` as the last word of its args. Read `../beads-run/unattended.md` first: it says when the mode is on, how a question becomes a `Needs a person` comment, and what never changes. If it says the mode is off, do what it says for that case: run this skill attended, or, when `/iwol:beads-run` started it, do none of its work and end with the result line. Nothing else in this section applies then.

With the mode on, everything above and in the files next to this one applies as written, except what this section lists. Its rule of thumb: **a run goes ahead with a fix, and stops at any other decision.** Wherever this skill or one of those files asks the user and this section doesn't name the case, record the question as `unattended.md` says, leave what it's about as it is, and carry on with the rest of the wave.

### The run

- **Step 0** adds the `Ship session <n>` comment as always, since `/iwol:beads-run` counts them, but doesn't rename the session.
- **The comments a run adds aren't in `wave-state.sh`'s output.** Read them from `bd` when a rule below needs one: `bd comments <sub-epic-id> --json` for the sub-epic's, `bd comments <bead-id> --json` for a bead's.
- **A missing test plan** (`test-plan none`): end the stage with the question recorded. `/iwol:beads-run` runs the test stage first, so this means something went wrong there.
- **Steps left for a person.** Under `Steps nobody automated: defer`, a step that needs a person stays `not run` in the plan and is recorded in a `Left for a person` comment on the sub-epic. *Steps left for a person* in `../beads-run/unattended.md` says when a step of the latest plan is one: by its number and title, never by its number alone. The script doesn't read those comments, so it still lists such a step in the re-test list (`retest`), and its group under `group-left` when the whole group is such steps. Read the two lists differently:
  - **`group-left`** asks whether the test stage finished the group. Leave a group out when every step in it is left for a person, whatever came after: the test stage did judge it. A `Re-test needed` comment doesn't change that. Any other `group-left` line means the test stage didn't finish: end the stage with the question recorded.
  - **`retest`** asks what has to run again. Leave a step out when it is left for a person, unless a `Re-test needed` comment names it and was added after the latest `Left for a person` comment that has the step's line: a fix touched it since it was deferred, so *Re-test* below takes it.
- **A changed file no bead lists, or leftover uncommitted changes from an interrupted fix round** (Step 1 item 2, and *Stage — Open the PRs* step 3): end the stage with the question recorded. Nothing can be committed or split safely until someone says whose they are.
- **A PR closed without merging** (`closed-unmerged`), a bead's or the refresh PR: record the question. Don't reopen it or open a replacement.
- **A `<ci-monitor-event>`** is still only a report, and the desktop app's Auto-fix still stays off on every wave PR. Unattended mode is this skill working without questions, never a second fixer.

### Triage and the fix round

Sort every item as *Stage — Triage* says, then act without waiting for a go-ahead, on these only:

- **Fix** items go to the fix round, which follows `../beads-implement/fix-mode.md` as written: fix mode reports to this skill and asks the user nothing. So do findings that didn't come through triage (*Stage — Fix round* step 1): a run fixes them all, and offers none for deferral.
- **Repair** items, and a shared cause fix mode reports: create the repair bead `shared-causes.md` describes, which is the fix it recommends over workarounds, and record `Repair bead <bead-id> created (run <n>): <cause>` on the sub-epic. All four of its steps apply, the fourth included: the findings and threads the repair bead replaces are deferred to it and answered, as written. That moves a fix to the bead that owns the file, inside this wave, and is the one deferral a run makes; nothing is ever deferred to a later wave or a follow-up bead without a person.
- **Re-run:** one re-run per PR head. Record `CI re-run on PR #<k> at <head sha> (run <n>)` on the PR's bead, or on the sub-epic for the refresh PR or for a bead that is `blocked` (`unattended.md` says why), as you start it. A head that already has that comment gets no second one: sort its failure again as a Fix or as **Broken by another PR**.
- **Broken by another PR, already fixed on `main`:** do **Sync with main**, as written.

Everything else waits for a person, each with its question recorded on the PR's bead. Leave the item's thread or comment unanswered and unresolved, which keeps the PR from merging:

- an item you'd sort as **Defer** or **Decline**. Give your view and the bucket you'd recommend in the question; never post the reply yourself. The round budget's advice to defer lower-priority items from the third summary on doesn't apply here: a run keeps fixing what it can fix;
- a **repeat** of a finding already decided on the same PR. Answering it with the earlier decision resolves the thread with nothing changed, and a reviewer that raises a point again may be saying the fix didn't work;
- the **round limit**: from a PR's 4th reviewer summary on, none of its findings go to Fix;
- a fix that needs another bead's file, or a finding fix mode wouldn't take for that reason (the undeclared-dependency case, and *A cause in another bead's file* in `shared-causes.md`), and a changed file that belongs to another bead (*Stage — Fix round* step 6);
- **Broken by another PR, not fixed yet**, including the choice of which side fixes it;
- a bead with no task-kind label to take a conventional-commit type from, and a shared file's hunk that could be either bead's.

### Re-test

Run the re-test list yourself, the way `../summarize-and-test/session-run-steps.md` gives a step its result: run the config's `Acceptance check:` again on the wave branch, then take each step as automated, run by this session, or needing a person. Run every group in this run. Record passes and failures as *Stage — Re-test* says, a failure's `Finding` with the step's full `Re-test:` line. Steps that need a person go by the config's `Steps nobody automated:` line: under `stop`, record the question on the sub-epic and end the stage; under `defer`, add a `Left for a person` comment on the sub-epic for them, in the form `unattended.md` gives, with each step's number and title copied from the latest plan. Being newer than the `Re-test needed` comment that brought a step back, it takes the step off the re-test list again until a later fix touches it.

### Opening the PRs

- **Titles under `conventional commit`:** use the title the skill would have proposed, without waiting for it to be confirmed. Take the type from the bead's task-kind label as written, and never add a `!`: a breaking change is a person's call.
- **Review options:** the ones the open run's `Unattended run <n> started` comment names after `reviews: `, and none when it names none. They're what the user gave `/iwol:beads-run`, so they count as asked for in this run (*Requested review options*). Take them only from that comment, read afresh each run, never from what the session remembers or from a note about an earlier wave.

### Reviews and CI that go nowhere

- **A review that didn't finish:** only the retry *When a review fails* in `<ship>/review-loop.md` lets a skill that reads once make without asking, recorded with the `Review retried` comment as it says.
- **A queued gating job** (*A queued gating job* in `ci-failures.md`) whose diagnosis finds every matching runner offline, with every listing run: recover the run once, recording `CI re-run on PR #<k> at <head sha> (run <n>)` first, or, for the run on `main` when closing the wave, `CI re-run on main, run <run-id> (run <n>)` on the sub-epic. A head or run that already has that comment isn't recovered again.
- **Anything else those two sections tell or ask the user** waits for a person, with the question recorded: the reviewer's usage limit or another error a retry won't fix, a withheld review, a request-failure reply, a request that went nowhere, a second failure after a retry, a partial review from the 4th summary on, and a runner listing that errors or lists no matching runner.

### Merging

In place of the user's yes, a PR that is ready by *Stage — Merge*'s conditions merges when all of these hold too:

- the config's `Merge without a person:` line says `when clean`;
- the config names both a reviewer and CI. Under "Reviewer: none" or `CI: none`, nothing but this session has checked the PR, so it waits for a person whatever that line says;
- none of the files it changes (`gh pr diff <k> --name-only`) matches the config's `Always needs a person:` line. Where that line describes a kind of change in words and you can't tell whether a file is one, it is;
- no question recorded in the open run still stands for its bead, or, for the refresh PR, for the sub-epic.

Merge those as the stage says, one at a time: its order rules, `merge-pr.sh`'s check and pin to the head you checked, and the separate merge call all apply. A ready PR that misses one of these conditions is **held**: record `Needs a person [run <n>]: PR #<k> is ready to merge; held because <which condition>` on its bead, and report it as "ready to merge, needs a person". If the reviewer leaves no formal GitHub approval, the record says so too. Never enable GitHub's auto-merge, here or anywhere.

### The refresh PR, closing and clean-up

- **The refresh PR** (`generated-once-per-wave.md`) follows the same rules as a bead PR, with its questions recorded on the sub-epic.
- **A conflict `wave-branch-conflicts.md` stops at** (the wave branch and one of its merged PRs differ): abort the merge as written, record the question on the sub-epic, and end the stage.
- **Close the wave, no run on `main` covers any of the wave's merges:** record the question, and leave the sub-epic open. Skipping the CI read is the user's OK to give.
- **Close the wave, the run that tells failed** (*A red run on `main`* in `ci-failures.md`): a flaky failure gets one re-run of that run, recorded as `CI re-run on main, run <run-id> (run <n>)` on the sub-epic; if the re-run fails too, it wasn't flaky. A failure the wave caused gets its repair bead as written, recorded like any other. One broken by another PR waits for a person.
- **The retrospective** is written as `retrospective.md` says. It asks nothing, so nothing changes.
- **Clean up** (`close-and-cleanup.md`) stops as written at the first thing that doesn't check out, with the question recorded. Its step 7 lists leftover worktrees in the report and removes none of them. This session's own wave worktree is removed only when `ExitWorktree` moved the session out of it first. When it reports that no worktree session is active, removing the worktree would delete the session's working directory with the run still to be closed and reported: leave it, detached at `origin/main` as step 3 left it, and list it in the report with the command that removes it once the session has ended.
- **The epic's last wave:** say the epic is complete, and leave it open.

### Ending a run

Watch as *Ending a run* says, in the background, for up to 30 minutes. Then, in place of *The offer*, give the one line per PR and end with the result line `unattended.md` gives:

- `Unattended result: wave closed`, once the sub-epic is closed, in place of the next wave's command;
- `Unattended result: run again — <what is pending, or what the next run does>; this run changed <what it pushed, merged, replied to, requested or recorded, or "nothing">`, when something outside is still pending, the watch saw something settle, or this run left work a new run would do: a fix round after a failed re-test, PRs to open, a sync, a merge, the refresh PR, the close;
- `Unattended result: stopped — <the open questions, one per line>`, when every bead and PR the wave still needs either waits for a person or is held, so another run would change nothing.

`/iwol:beads-run` starts the next run, which begins at Step 0 like any other and takes nothing from this one.

## Running commands

Run `bd` and `gh` once per bead or PR, each as its own call (independent calls can go out together), with the IDs and numbers written into the command. Don't loop over them in the shell (`for n in $PRS; do gh …; done`) or feed one command's output into another through a variable: in a worktree-isolated Claude Code session the guard refuses both. The scripts loop inside themselves, so each runs as a single `bash` call.

Write a reply or a PR comment to a file outside the worktree (`mktemp` prints a path; use the path it printed), never inline: an inline body breaks on newlines, backticks and code fences, and a file left in the worktree shows up as a change no bead lists and stops the clean-up from removing the worktree.

```bash
# Copy one bead's files from the wave branch onto its bead branch
git switch <bead-branch> && git checkout <wave-branch> -- <file> <file>   # git rm any the bead deleted

# Does a bead branch contain a prerequisite's merge commit? (exit status 0 means yes; fetch first)
git merge-base --is-ancestor <merge sha> origin/<bead-branch>

# For a reviewer whose Clean: line names no head marker: the commit each of its reviews covered,
# and its reactions on the PR (its REST login is in the config)
gh api repos/{owner}/{repo}/pulls/<n>/reviews --jq '.[] | select(.user.login == "<reviewer login>") | {submitted_at, commit_id, state}'
gh api repos/{owner}/{repo}/issues/<n>/reactions --jq '.[] | select(.user.login == "<reviewer login>") | {content, created_at}'
```
