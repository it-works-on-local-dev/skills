---
name: beads-summarize-and-test
description: Summarize the work done on a Beads epic, verify it against the actual codebase (committed or not), then walk the user through manual testing one step at a time, splitting a long test into groups run one per session. Use when the user runs /iwol:beads-summarize-and-test, or asks to "summarize and test this epic", "walk me through testing this epic", or hands over an epic ID after implementation and wants a brief recap plus guided manual verification. Failures are recorded on the beads and handed to /iwol:beads-ship, which fixes them, opens one PR per bead and closes the wave. Do not use for running/implementing beads — that is beads-implement. For changes that aren't a Beads wave, use /iwol:summarize-and-test.
---

# Beads Summarize and Test

Recap what an epic actually did, confirm it against the real codebase, then hand the user a guided, one-step-at-a-time manual test script with concrete URLs. Brevity is the point — this is a wrap-up tool, not a report.

It sits between `/iwol:beads-implement` and `/iwol:beads-ship` and is normally run on a wave's sub-epic. It finds problems and records them; it never fixes them. `/iwol:beads-ship` reads what this skill records and takes it from there.

Read `.claude/iwol-config.md` first. It holds everything specific to this repository: check commands, generated files, local services, the PR reviewer and merge rules. If it's missing, stop and ask the user to run `/iwol:setup`, which creates it, giving the command in a `text` block.

## Recording a finding

Every finding, a mismatch in Step 2's codebase check or a failed step in Step 4, goes on a bead as a `Finding` comment, and the bead is reopened. `/iwol:beads-ship` rebuilds its picture only from `bd` and git, so it never sees a finding kept anywhere else, and would open a PR for work already known to be wrong. The block is defined under *`Finding`* in `../beads-ship/state-formats.md`:

```
Finding [<source>]: <one-line summary>
Where: <file:line, or screen and URL>
Expected: <what should happen>
Actual: <what happens>
Re-test: Step <step> — <title>: start <URL, or device and screen or deep link>; setup <what to do first, or "none">; <action>; <expected result>
Context: <where it came from>
```

- `<step>`, here and in the reopen reason below, is the step's number in the plan: `3` in a plan of one group, `2.3` in a plan with groups.
- `<source>` is `manual test, step <k> of <total>` for a failed step in a plan of one group, where `step 3 of 6` names the plan's step `3`; `manual test, step <g>.<k>` for one in a plan with groups; and `codebase check` for a claim the code doesn't match or a criterion not met.
- For a failed step, `Expected:` is what the step said should happen and `Actual:` what the user saw. `Where:` gives a `file:line` only if known.
- `Re-test:` is the step's line from the latest plan, without its bead list and result, so the fix's worker, who sees only the bead, can reproduce the problem. It's `none` for a codebase-check finding unless a test step covers it.
- `Context:` is `manual test session <date>`, with the date as `YYYY-MM-DD`.

Write the comment to a file `mktemp` makes, outside the worktree (a file inside it would show up as a change no bead lists), and add it with `bd comments add <bead-id> -f <file>`. Then reopen the bead, so `bd` doesn't show it as done: `bd reopen <bead-id> --reason "<reason>"`. The reason is `Manual test step <step> failed: <one-line summary>` for a failed step, and the finding's one-line summary for a codebase-check mismatch, as *Statuses* in `../beads-ship/state-formats.md` defines them.

## Step 0 — Require the epic ID (hard stop)

This skill operates on a specific Beads epic ID — normally a wave's sub-epic.

If no epic ID is present in the conversation or command args, **stop immediately**. Do not guess, do not list epics and pick one, do not infer it from recent git history. Ask the user for the epic ID plainly, then end the turn and wait.

If the ID doesn't resolve to a real bead, say so and stop.

The test runs the code in this session's folder, so for a wave's sub-epic whose branch still exists (`git branch --list 'feature/<sub-epic-id>-*'`), move into the worktree that holds it, where `/iwol:beads-implement` checked it out, as *Entering one* in `../implement/worktrees.md` says. Do it before reading any git state, unless this session is already there. A wave started before waves had their own worktrees may be in the main checkout; *Entering one* then stops and tells the user to run from there.

## Step 1 — Gather the epic's actual scope

Load the epic and walk its children (recursively through sub-epics) via `bd show`/`bd dep list` or equivalent. For each closed/done child, read its description, acceptance criteria, and any close notes. Ignore anything still open or blocked — this skill summarizes and tests what's *done*, and should flag incomplete children rather than testing them. The exception is a bead that an earlier session of this skill reopened because of an open `Finding [manual test…]` or `Finding [codebase check]` comment, open as *Open findings* in `../beads-ship/state-formats.md` defines it. Its work was done, so include it and mention its open findings.

Then read the sub-epic's latest `Manual test plan` comment (see *Saving the plan*). If any step's current result, worked out as *A step's current result* in `../beads-ship/state-formats.md` says, is still `not run`, an earlier session split the test into groups or stopped early, and this session carries on with it. Skip Steps 2 and 3 for the beads the plan already covers, and go to *Continuing a split test* in Step 4.

## Step 2 — Verify against the codebase, not against the beads' claims

Beads describe intent; the working tree is ground truth. For every child bead's claimed changes:

- Confirm the files it claims to touch actually exist and contain the described change (`git diff`, `git log`, `Read` the current file — check committed AND uncommitted state, since work may not be committed yet).
- Do not re-run full test suites here unless something looks contradictory — if a prior orchestration pass (e.g. `beads-implement`) already verified this epic's work, trust that unless the working tree has changed since. Spend effort on catching drift between what a bead *says* happened and what is *actually in the repo* — stale claims, half-applied diffs, files that were reverted after being marked done.
- Note anything that doesn't match: claimed but missing, described differently than implemented, or silently reverted.
- Record each mismatch on its bead as *Recording a finding* says, with the source `codebase check`, so the next session can see it.

**Then check the plan's criteria against the code.** The beads can each match their own claims and the wave still miss what the plan asked for. Run `python3 <this skill's folder>/../beads-decompose-plan/scripts/coverage.py wave <sub-epic-id>`; the script is in the `beads-decompose-plan` skill's folder, next to this one, and the path is given in full because the session's folder is the wave's worktree. It prints the epic's numbered acceptance criteria with the beads that cover each, names the ones this wave covers, and on the epic's last wave says that every criterion should now hold. Take the wave's criteria, or all of them on the last wave, and judge each from the working tree, not from a bead's status or report: a closed bead says someone finished, not that the outcome holds.

- The verdict is one of **met**, **missing** (the behaviour isn't there), **partial** (some of it is) or **contradicted** (the code does something the criterion rules out).
- The criterion's check says what evidence to look for. `test`: a test that would fail without the behaviour; read it, don't run the suite. `CI`: the check that covers it. `manual`: a step in Step 4's plan that exercises it.
- Record anything but met on the bead that covers the criterion, as *Recording a finding* says, which reopens the bead. The finding's first line is `Finding [codebase check]: AC-<n> <partial|missing|contradicted>: <summary>`, such as `Finding [codebase check]: AC-3 partial: …`.
- Also note behaviour the wave added that no criterion and no bead asked for. It gets a line in the summary, not a finding: whether it stays is the owner's call.

If the script says the epic has no numbered criteria, as for an epic decomposed before criteria were numbered, or `python3` isn't installed, skip this check and say so in the summary.

Keep this step internal — its output feeds the summary and the test plan, but don't dump raw diffs or file listings on the user.

## Step 3 — Give a brief summary

Read `../summarize-and-test/test-session.md`, and give the summary its *The summary* section describes, with one line per completed child bead, not the bead's title verbatim. With no mismatches, still give their half-line: don't skip it silently. The summary also has:

- one line for the criteria check: how many of the criteria in scope hold, each one that doesn't with its verdict, and anything the wave added that nobody asked for;
- when the epic has open or blocked children, one line naming them, so the user knows the summary is partial.

No architecture explanations, no restating acceptance criteria, and no "here's what we'll do next" preamble beyond the one-line transition into testing.

## Step 4 — Build the test plan, but reveal it one step at a time

Before showing anything, silently plan the full sequence of manual test steps covering every completed child's user-observable behavior, with at least one step for each criterion in Step 2's scope whose check is `manual`. Write, split and run the steps by `../summarize-and-test/test-steps.md`: how each step reads, groups of about 10 steps with one group per session (more only if the user asks, as *One group per session* in `../summarize-and-test/test-session.md` says), and one step per message. Read it before planning. The rest of this step covers what's specific to a wave: naming the session, recording failures, saving the plan, the close, and continuing a split test.

Save the plan before sending the first step (see *Saving the plan*), so the next session can pick it up.

### Naming the session

Once you have the plan (built and saved, or, when continuing a split test, read from the sub-epic and, if late beads added steps, saved again), and before sending the first step, name the session `[<id>] summarize and test`, where `<id>` is the ID this skill was run with, normally the sub-epic. In a plan with groups, add the group this session runs: `[<id>] summarize and test-<group>`, e.g. `[acme-v1.6] summarize and test-2`, and `-1` for the first group. Don't name it any earlier, such as while entering the worktree in Step 0: until the plan is built you don't know whether it has groups, and a session named too soon keeps the name without its group. If this session already has a name from this skill that doesn't match, correct it. Rename it with the Claude desktop app's session-title tool (`set_session_title` with the session `self`; load it with ToolSearch if it's deferred). Where there's no such tool, as in the CLI, skip this without mentioning it. If the app asks the user to approve the new title, because they named the session themselves, leave it to them.

### Recording a failure

Record each failure as *Recording a finding* says, on the bead whose behaviour the step covers. If the step covers several beads, pick the one whose files are most likely at fault, or ask. The one line you tell the user names the bead it went on.

If the user wants it fixed right away, explain that fixes run through `/iwol:beads-ship`. That way the fix gets a new sub-agent, central verification and a re-test. Offer to end testing here so they can start it.

### Saving the plan

Save the whole plan as one comment on the sub-epic: once before the first step, with every step `not run`, and again whenever a session's testing ends (after its group's last step, or when the user stops early), with the results so far. Each save is a new comment, added from a file as *Recording a finding* adds one (`bd comments add <sub-epic-id> -f <file>`), and the latest is always the current state. The plan is defined under *`Manual test plan`* in `../beads-ship/state-formats.md`:

```
Manual test plan (<date>)
<notes, if any, such as setup several steps share>
Group <g> of <G> — <title>
Step <step> — <title> [<bead-id>, …]: start <URL, or device and screen or deep link>; setup <what to do first, or "none">; <action>; <expected> — <result>
…
Beads covered: <bead-id>, …
```

- `<date>` is `YYYY-MM-DD`. Notes are optional, and no skill reads them.
- `Group` lines come only in a plan with groups, before each group's steps, and `<step>` is numbered as `../summarize-and-test/test-steps.md` says.
- `<result>` is `pass`, `pass (re-tested <date>)`, `fail (finding <finding id>)`, `blocked` or `not run`, where `<finding id>` is the first 8 characters of the finding comment's `id` in `bd comments <bead-id> --json`. A step this session didn't run keeps its current result, the newest of three as *A step's current result* in `../beads-ship/state-formats.md` says: its mark in the previous plan; `pass (re-tested <date>)`, from a later `Re-tested` comment on the sub-epic that names it; or `fail (finding <finding id>)`, from a later `Finding [manual test, step <step>]` on one of its beads. `/iwol:beads-ship` records re-test results only in those comments, so a newer plan carries them forward.
- The bead list names every bead whose behaviour the step depends on. Each bead gets its own PR, and `/iwol:beads-ship` uses these lists to work out which steps to re-run after fixing a bead, and to write each PR's description.
- `Beads covered:` lists every completed bead the plan accounts for, whether through steps or checked without one (docs, tests, changes with nothing to see on screen, things you verified yourself).

Then close as *The close* in `../summarize-and-test/test-session.md` says. Here every next step runs in a new session, with the real id in its command. While groups remain, the block holds:

```text
/iwol:beads-summarize-and-test <sub-epic id>
```

After the last group, it holds:

```text
/iwol:beads-ship <sub-epic id>
```

### Continuing a split test

When the latest plan still has steps whose current result is `not run`, carry on with it as *Continuing a split test* in `../summarize-and-test/test-session.md` says. What's particular to a wave:

- **What the plan doesn't cover** is beads: completed children, as Step 1 gathers them, that its `Beads covered` line doesn't list, such as a bead that was `blocked` when the plan was made and has closed since. If the plan has no `Beads covered` line (it was saved before this format), count the beads its step lines name as covered. Run Step 2 on the late beads, and add them all to `Beads covered` when you save the plan again.
- **Numbering.** A plan whose steps have plain numbers (one group, or saved before groups) keeps them, as *`Manual test plan`* in `../beads-ship/state-formats.md` says: `/iwol:beads-ship` looks steps up by number in the latest plan, so a changed number sends a re-test to the wrong step or drops it. Number only the new group's steps `<g>.<step>`. Or, if the plan stays at about 10 steps, add the late steps to its one group with the next plain numbers, and say the new total.
- **The steps to run** are those whose current result is still `not run`. A later result means `/iwol:beads-ship` has already re-tested the step, so skip it.
- **Setup.** Do each step's recorded setup again before sending it. If the step relies on something the group's earlier steps set up, set that up again too, yourself where you can.
- **The opening line** says what the earlier groups found: passes, failures, and the beads the findings went on.
- If the user wants a new plan instead, start again from Step 2.

## Non-goals

- Don't run or implement beads — that's `beads-implement`.
- Don't write or edit code as part of this skill, even to fix something the user finds while testing. Record a finding; `/iwol:beads-ship` runs the fix.
- Don't commit, open a PR, or close beads. That's `/iwol:beads-ship`.
