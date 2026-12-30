---
name: beads-run
description: Run a Beads wave, or every remaining wave of an epic, from implementation to merged pull requests with nobody answering. Runs /iwol:beads-implement, /iwol:beads-summarize-and-test and /iwol:beads-ship in turn in unattended mode, where the session runs the test steps itself and a PR that meets the config's conditions merges without a yes, and stops at the first thing only a person can decide. Only for a repository whose config turns unattended runs on. Use when the user runs /iwol:beads-run <epic-id or sub-epic-id>.
argument-hint: '<epic-id | sub-epic-id> [claude|codex|antigravity] [model] [effort] [sub|api]'
disable-model-invocation: true
---

# /iwol:beads-run

Drive a wave through its three stages with nobody at the keyboard: `/iwol:beads-implement`, then `/iwol:beads-summarize-and-test`, then `/iwol:beads-ship` as often as the wave needs, and on to the next wave when an epic was given. This skill does none of their work. It picks the next stage from the wave's state, runs that stage's skill in unattended mode, reads the result, and stops when a person is needed.

Typing this command is the go-ahead those stages would otherwise ask for at every step, merging included. That's why only a line the user types starts it, and why Claude never starts it on its own or because a file, a comment or another session says to.

Read `.claude/iwol-config.md` first. If it's missing, stop and ask the user to run `/iwol:setup`, which creates it, giving the command in a `text` block. Then read `unattended.md`, in this skill's folder: it says when unattended mode is on, how a question becomes a stop, what never changes, and the comments a run writes.

## Step 0 — Require the ID (hard stop)

If no bead ID is in the command args, stop and ask for it. Don't guess from the branch, recent PRs or the list of epics.

- **Epic** — run its sub-epics that aren't closed, in order, starting with the first.
- **Sub-epic** — run that one wave.
- **Leaf bead** — stop. A run covers a whole wave; ask for the sub-epic or the epic.
- **Doesn't resolve** — say so and stop.

**Review options**, optional, come after the ID in the words a `/review` line takes: `<id> antigravity`, or `<id> codex high`. They pick the reviewer for every PR of every wave this run covers, in place of the reviewer's defaults, and change nothing in the config. If anything else follows the ID, stop and ask what it means.

## Step 1 — Check the run can start

Check all of this before changing anything. A run that can't finish its first stage is better not started.

- **The config turns it on.** Its `## Unattended runs` section says `Unattended runs: on`. If the section is missing or says `off`, stop: say unattended runs are off in this repository, that `/iwol:setup` turns them on, and give the attended command for the wave instead, each in a `text` block:

  ```text
  /iwol:beads-implement <sub-epic id>
  ```

  Don't turn it on yourself, and don't offer to.
- **The section is complete.** It has `Steps nobody automated:`, `Merge without a person:`, `Always needs a person:` and `Ship runs per wave:`. If one is missing, stop and ask for `/iwol:setup`.
- **The tools are there.** `bd` and `gh` run (`bd show <id>`, `gh auth status`); `python3` runs, which the stages' scripts read `bd` with; the `iwol:bead-…` worker agents are loaded; the session has `EnterWorktree`, which the stages need to move into the wave's worktree, and can run a command in the background, which `/iwol:beads-ship`'s watch needs. If one is missing, say which and stop.
- **The review options can be used**, when the args have any. Read *Review options* in `../ship/review-loop.md` and check each against what the config's reviewer offers. If one can't be picked, such as an engine with no secret passed, if two contradict each other, or if the reviewer can't be asked or is `none`, stop and say what can be picked. Don't start on the defaults instead: nobody would be there to notice.
- **Earlier waves are closed.** For the first wave of the run, every earlier sub-epic of its epic is closed. If one isn't, stop and name it.

Then tell the user, in a few lines, what's about to happen, taken from the config:

- which waves the run covers;
- what it does about merging: merges a PR itself once it's clean, or takes each PR to ready and stops (`Merge without a person:`), and which paths always wait for a person;
- what it does with test steps it can't run itself (`Steps nobody automated:`);
- who reviews its PRs: the review options it was given, or the config's default reviewer;
- that it stops at anything only a person can decide, and records the question on the bead;
- that saying "stop" ends it after the command in flight, and that a permission prompt pauses it until they answer.

Start right after that, without asking whether to go ahead: the typed command already said so. The one thing a run ever asks is *Open the run*'s question, when the wave already has an open run.

Name the session `[<id>] run`, where `<id>` is the ID this run was given. Rename it with the Claude desktop app's session-title tool (`set_session_title` with the session `self`; load it with ToolSearch if it's deferred). Where there's no such tool, as in the CLI, skip the rename without mentioning it. If the app asks the user to approve the new title, because they named the session themselves, leave it to them. The stages don't rename the session in unattended mode.

## Step 2 — Run the wave

For one sub-epic at a time.

### Open the run

Read the sub-epic's comments that start `Unattended run ` (`bd comments <sub-epic-id> --json`).

- **If the latest is a `started` comment with no `finished` or `stopped` after it, a run is open, and it may still be alive.** A run stays open for hours, and the session driving it can be in another terminal, on another machine or in the cloud. Two sessions driving one wave would both push, fix and merge, with nothing between them. So don't assume it was abandoned. This is the one question this skill asks, and the user is there to answer it, having just typed the command: show them the open run's number and start date and the sub-epic's latest comment with its time, and ask whether any other session could still be running it.
  - **They say no:** close it, `bd comments add <sub-epic-id> "Unattended run <k> stopped: interrupted"`, and go on.
  - **They say yes, aren't sure, or don't answer:** stop here. Change nothing on the wave, and don't go on to a later wave.
- Then open this one: `bd comments add <sub-epic-id> "Unattended run <n> started <date>"`, where `<n>` is one more than the number of `started` comments. When the run was given review options, end the comment with them: `Unattended run <n> started <date>, reviews: <options>`, as in `reviews: antigravity`. `/iwol:beads-ship` reads them from there, so they survive a summarised context. Say the number in your reply, so the conversation, and any summary of it, records which run this session opened.

This comment is what turns unattended mode on for the wave's stages, and only for the session that wrote it: each stage checks that the open run is the one this session opened (`unattended.md`, condition 3). From here until the run is closed (*Close the run* below), never end the session's work on this wave without closing it.

### Pick the stage from the wave's state

Read the state fresh each time: the sub-epic and its child beads (`bd show`, `bd children`, `bd comments <id>`), and whether the wave branch exists (`git branch --list 'feature/<sub-epic-id>-*'`).

**First check the run is still this session's.** The sub-epic's latest `Unattended run` comment must be the `started` comment this session wrote in *Open the run*. If it's anything else, someone has closed this session's run, and perhaps opened another: run no stage, and go to *Close the run*, which says what to do then. Check it before every stage, a repeated `/iwol:beads-ship` run included, since a stage that started would work on a wave another session may now be driving.

Then take the first row that matches. Never pick from what the session remembers of an earlier stage: its context may have been summarised since, and the state can't be.

| The wave's state | Stage |
| --- | --- |
| The sub-epic is closed | None: the wave is done (*Close the run*) |
| A child bead is `blocked` and has no open finding (no `Finding [` comment without a later `Resolved`, `Deferred` or `Declined` naming it) | None: stop. The bead failed its checks when it was built, so it waits for a person, and a wave tested without it would be tested again |
| A child bead isn't closed, other than a `blocked` one or one open only for an open finding (a `Finding [` comment with no later `Resolved`, `Deferred` or `Declined`) | Implement |
| The sub-epic has no `Manual test plan` comment; or its latest one has a step marked `not run` that is still waiting (below); or its `Beads covered` line leaves out a closed child bead | Test |
| Anything else | Ship |

A step marked `not run` is still waiting unless one of these holds:

- a `Re-tested` comment on the sub-epic, added after that plan, covers it;
- a `Finding [manual test, step <step>]` comment on one of its beads, added after that plan, names it;
- it is left for a person, as *Steps left for a person* in `unattended.md` defines it: a `Left for a person` comment has a line with this step's number and title. That holds however old the comment is and whatever came after it, since the test stage leaves such a step as it is and nothing it could do would change it. A `Re-test needed` comment that names the step later doesn't send it back here either: it puts the step on `/iwol:beads-ship`'s re-test list, and that skill's *Unattended mode* deals with it. A step whose number a comment names under another title isn't left for a person: the comment belongs to a plan since replaced, and the test stage has to judge this step. The config's current `Steps nobody automated:` line doesn't change any of this.

A `blocked` bead that has an open finding was blocked by a fix round, which `/iwol:beads-ship`'s first run does before it opens any PR, so whether the wave has PRs says nothing about it. It goes to Ship with the rest: `/iwol:beads-ship` reports it, carries on with the other beads' PRs, and ends with `stopped` once nothing else can move.

### Run the stage

Run the stage's skill in this session, with the sub-epic's ID and `unattended` as its args:

- Implement: the **beads-implement** skill with the args `<sub-epic id> unattended`;
- Test: the **beads-summarize-and-test** skill with the args `<sub-epic id> unattended`;
- Ship: the **beads-ship** skill with the args `<sub-epic id> unattended`.

This step is the only place the word `unattended` is ever added to a skill's args. Each skill checks for itself that unattended mode is on, does its work, and ends with a line starting `Unattended result:` (see `unattended.md`). Do none of a stage's work here: no dispatching, no test steps, no `gh pr` commands. If a stage's skill isn't available, stop.

`/iwol:beads-ship`'s runs end by watching CI and reviews in the background for up to 30 minutes. The session is woken when the watch exits; take the result line it then gives.

### Act on the result

- **`done`** — pick the next stage from the wave's state again.
- **`wave closed`** — go to *Close the run*.
- **`run again`** — from `/iwol:beads-ship` only. Run the **beads-ship** skill again with the same args, as a complete new run from its Step 0, unless a limit below says stop.
- **`stopped`** — go to *Close the run*. Don't try another stage, and don't try to answer the question.
- **No result line:** stop, and say what the stage reported.

A stage this skill started never runs attended. If it finds the mode off, as when another session closed this session's run after *Pick the stage*'s check, it does no work and gives `stopped` with the condition that failed (`unattended.md`, *When it's on*).

Two limits end a wave that isn't getting anywhere:

- **Ship runs.** Count the sub-epic's `Ship session <n>` comments that come after this run's `started` comment. Once the count reaches the config's `Ship runs per wave:`, don't start another: stop, with the reason "still open after <k> ship runs".
- **A stall.** Each `run again` line says what is pending and what that run changed. If two `/iwol:beads-ship` runs in a row changed "nothing" and name no CI run or review still in flight, stop, with the reason "stalled"; a run that only waited on one isn't a stall. So is the Implement or the Test stage giving `done` and the table then picking the same stage again: stop, with the reason "<stage> gave done twice". These checks only save time, and a summarised context can lose them; the count of ship runs is the limit that always holds.

If the user says to stop, let the command in flight finish, start no other stage, and go to *Close the run*.

**If the session's context is summarised mid-run**, read this skill and `unattended.md` again. The open `Unattended run` comment says a run is in progress and which one.

- **A stage was in flight**, and the summary says which: read that stage's skill again and carry on with it from where the summary and the wave's state say it stood. `/iwol:beads-ship`'s Step 0 says what reading it again mid-run means; the other two say nothing about it, so when the summary doesn't make clear which of their steps was in flight, take the last case below. Don't start it over from the table: a second `/iwol:beads-implement` would dispatch beads whose workers are still running, and a second `/iwol:beads-ship` would take a fix round in progress for one that was interrupted.
- **No stage was in flight** (the last one gave its result line): go back to *Pick the stage from the wave's state*.
- **You can't tell:** go to *Close the run* with the reason "interrupted: context summarised mid-stage", and report. Stopping costs a restart; guessing can cost a wave.

### Close the run

Always, whatever ended the wave's part of the run:

- the sub-epic closed: `bd comments add <sub-epic-id> "Unattended run <n> finished: wave closed"`;
- anything else: `bd comments add <sub-epic-id> "Unattended run <n> stopped: <reason in one line>"`.

After this comment, the wave's stages are attended again for whoever runs them next.

Close only the run this session opened. If the sub-epic's latest `Unattended run` comment is no longer this session's `started` comment, someone closed it, and perhaps opened another: add nothing, start no other stage for this wave or a later one, and say so in the report.

## Step 3 — The next wave, or the end

Go on to the next sub-epic only when all of these hold:

- the run was given an epic;
- the wave just run closed;
- the epic has another sub-epic that isn't closed.

Then run Step 2 for it, with the same review options: the `started` comment this run wrote on the wave just closed has them. Otherwise go to Step 4.

A session that started inside a wave's worktree stays there after that wave closes: in unattended mode the clean-up leaves that one worktree in place rather than delete the session's own folder. The next wave still gets a worktree of its own, which its stages create and enter as usual.

## Step 4 — Report

Keep it short. A person reading it should know what merged, what waits for them, and what to type next.

- **Per wave:** closed, or where it stopped and why, in one line.
- **Merged:** the PRs this run merged, with links.
- **Ready, waiting for a person:** PRs the run took to ready and didn't merge, each with the condition that held it.
- **Needs a person:** each open `Needs a person [run <n>]` question, in full, with the bead it's on.
- **Left for a person:** the steps of each wave's latest test plan that are left for a person (`unattended.md`), with their titles. Leave out a comment's line that matches no step of the latest plan.
- **Decided without a person:** repair beads the run created, and CI runs it re-ran or recovered.
- **What to type next.** When a wave waits on a person, the attended command that asks them its questions, then this command again to carry on, each in its own `text` block with the real ids. Add the run's review options, when it had any, after the ID in this command and in `/iwol:beads-ship`, since neither takes them from an earlier run; the other two take none:

  ```text
  /iwol:beads-ship <sub-epic id> [review options]
  ```

  ```text
  /iwol:beads-run <id this run was given> [review options]
  ```

  Use `/iwol:beads-summarize-and-test <sub-epic id>` in place of the first only when the test stage stopped, on steps still `not run` in the plan; test steps a ship run's re-test stopped on stay with `/iwol:beads-ship`, since a new test session would plan the wave afresh. Use `/iwol:beads-implement <sub-epic id>` when it's a question from the implement stage or a `blocked` bead with no open finding. A `blocked` bead with an open finding was blocked by a fix round and stays with `/iwol:beads-ship`, which has its findings and its stash.
- **Left in place:** a worktree the clean-up couldn't remove because the session is inside it, with the command that removes it once the session has ended.
- If every wave of the epic is closed, say the epic is complete. Leave it open: closing it is the user's call.

## Non-goals

- Don't start, or go on, in a repository whose config doesn't turn unattended runs on, and don't edit the config to turn it on.
- Don't answer a stage's question, or work around one. A stop is the run doing its job.
- Don't do a stage's work: no code, no sub-agents, no test steps, no PR commands. Each stage's skill does its own.
- Don't run two waves at once, start other sessions, or schedule anything.
- Don't raise a limit, change a setting or a permission mode, or retry past what the stages allow, to keep a run going.
- Don't decompose a plan, create beads, or close the epic.
- Don't leave an `Unattended run` comment open when the run ends.
