---
name: beads-decompose-plan
description: Decompose an implementation plan into a graph of beads (work items) — one epic for the plan, sub-epics as strictly sequential execution waves whose beads all run in parallel, each bead labelled with agent fit, effort, and task kind. Use this skill whenever the user wants to turn a plan, spec, RFC, roadmap, or design doc into beads, tickets, or work items, or says things like "break this plan into beads", "decompose this into work items", "create beads from this plan", "split this plan up for sub-agents", or hands over a plan file and asks for it to be sliced into tasks. Always use this skill for plan decomposition — do not write beads ad hoc without it.
effort: xhigh
---

# Plan to Beads

Turn a whole implementation plan into a graph of beads that separate agents can pick up and execute in parallel.

The thing that makes this hard: each bead is later handed to a **different agent that sees only that bead's text**. It has no access to the plan, no access to this conversation, and no way to ask a follow-up question. A bead that reads well next to the plan and is useless on its own is the default failure mode. Write every bead as if it were the only thing on the worker's screen, because it will be.

Read `.claude/iwol-config.md` first. It holds everything specific to this repository: check commands, generated files, local services, the PR reviewer and merge rules. If it's missing, stop and ask the user to run `/iwol:setup`, which creates it, giving the command in a `text` block.

## Step 0 — Require the plan file (hard stop)

This skill operates on a plan file. Before doing anything else, check whether the user has given a path to it.

If no path is present in the conversation, **stop immediately**. Do not guess a filename, do not glob the working directory for something plan-shaped, do not offer to decompose from a description in the chat, and do not start drafting beads. Tell the user plainly that a path to the plan file is required and ask them for it. Then end the turn and wait.

If a path is given but does not exist or cannot be read, say so and stop. A wrong file silently decomposed is worse than no decomposition at all.

Only once a readable plan file is in hand, continue.

## Step 1 — Read and map the plan

Read the whole plan before writing anything. Build a picture of:

- The phases the plan defines, in order, and what each delivers. These inform the ordering, but they do **not** map one-to-one onto sub-epics — sub-epics are execution waves, derived in Step 2 from what can actually run at the same time.
- Which pieces of work are genuinely independent, and which touch the same surface or depend on each other's output and therefore cannot run at once.
- Constraints, conventions, non-goals, and decisions already settled in the plan — these have to be carried into individual beads, since the worker cannot see the plan. The same goes for the rules in the config's *Principles* section, when it has one: a rule that bears on a bead goes into that bead as a constraint.
- The plan's acceptance criteria, by number. `/iwol:grill-me` writes them as `AC-1`, `AC-2`, … with a check method each (`test`, `manual` or `CI`). If the plan's criteria aren't numbered, number them yourself in the order they appear, and give each the check method that fits; don't edit a plan file to do it. If the plan states no criteria at all, there is nothing to check coverage against: carry on, leave `criteria` empty in Step 4, and say so in the summary.

If the plan is ambiguous on something that materially changes the decomposition, ask the user before writing beads rather than inventing an answer.

## Step 2 — Build the structure

- The whole plan becomes **one epic**.
- Each **sub-epic is an execution wave**: a set of beads that all run **simultaneously**, in parallel, with no ordering between them.
- Each sub-epic gets **small coding tasks** underneath.

Each bead is also a unit of review. After a wave is built and tested, `/iwol:beads-ship` opens one pull request per bead, and each PR is reviewed and merged on its own. So the way you split work into beads decides how big the PRs are.

This structure exists because of how the companion `/iwol:beads-implement` skill is used: the user runs one prompt per sub-epic, in numeric order — `/iwol:beads-implement <epic>.1`, then `/iwol:beads-implement <epic>.2`, and so on — and each run fans **every** bead of that sub-epic out to sub-agents **at once**. There is no "run this bead first, then the rest" inside a sub-epic. Ever.

The hard rule that follows: **a bead must never depend on a sibling in its own sub-epic.** Dependencies only ever point at beads in earlier sub-epics. If two pieces of work inside one of the plan's phases must be sequenced — they share a file, one consumes the other's output — that is not one sub-epic with an internal dependency; it is **two consecutive sub-epics**. Split the plan's phase. The plan's phases are thematic groupings; the sub-epics are execution layers, and when the two disagree, the execution layers win.

Derive the sub-epics like dependency layers: wave 1 is everything startable immediately; wave 2 is everything unblocked once wave 1 is done; and so on. A sub-epic containing a single bead is perfectly fine and common — a lone prerequisite is its own wave, not a straggler to bolt onto its dependents. Do not pad a wave for symmetry, and do not merge waves to reduce their count.

Within a wave, beads must also be **file-disjoint**: agents run concurrently on the same working tree, so two beads that edit the same file cannot share a wave even if neither logically depends on the other — put them in consecutive waves. Docs count too: two beads updating one doc would collide when their PRs merge. The only exceptions are the generated files listed in `.claude/iwol-config.md`, which tooling rebuilds.

**Shared capabilities come first.** When several beads in a wave would each need the same shared capability (a UI kit component, a data-layer helper, a layout or navigation setting), make that capability its own bead in an earlier wave. A wave of just that one bead is fine: it's a small prep PR that merges before the wave starts, because `/iwol:beads-implement` won't start a wave until every earlier wave's sub-epic is closed, and a sub-epic closes only once its PRs have merged. The beads that need it can't build it themselves: they'd all be editing the same shared file in one wave. Left without it, each bead builds its own copy or works around the gap on its own screen, the copies drift apart, and a later bead has to fold them back into the shared code.

Size beads so a single agent can finish one cleanly in one sitting. A bead that quietly contains three unrelated pieces of work is really three beads.

Size them for review as well. A `code-change` or `test-only` bead should produce a diff a reviewer can read in one sitting: aim for **about 1,000 changed lines or fewer, tests included**. Wave-sized PRs of tens of thousands of lines have needed four to six review rounds each, because no single review covered them, and even one bead's worth of work often runs to several thousand lines. When a bead would run larger, split it along a seam where the first part stands alone. For example, a schema change with its database tests, then in the next wave the server function that uses it. Accept the extra wave; a smaller PR is worth it.

## Step 3 — Label every bead

Every bead gets exactly one label from each of the three sets below.

### Agent fit

- `agent:sonnet` — small to medium tasks; the work a junior to mid-level developer would handle.
- `agent:opus` — work that needs a senior developer.

### Effort

`effort:low`, `effort:medium`, `effort:high`, or `effort:xhigh`, based on what it takes to complete the task successfully *and* cleanly — not just to get something working.

### Task kind

Exactly one per bead:

- `code-change` — creates or modifies files (features, fixes, refactors, config edits)
- `review-only` — reads code, produces findings
- `research` — investigation or spike; output is notes
- `docs` — documentation writing
- `test-only` — adds or fixes tests only

When torn between `code-change` and anything else, apply the tiebreaker: if the bead requires writing files, it is `code-change`.

### Criteria covered

A bead also gets one `covers:AC-<n>` label for each plan criterion it covers: a criterion whose outcome can be observed once this bead is done. When an outcome takes beads in several waves, the bead in the last of them covers it, since its completion is what makes the outcome true. When beads in one wave each deliver part of it, each of them covers it. A bead that only prepares the ground, such as a shared capability in an earlier wave, covers nothing, and that's fine. Workers aren't shown labels, so the number never reaches them; Step 5 has the bead restate the criterion in its own words.

### A note on `bd create --parent`

Pass `--no-inherit-labels` alongside `--labels` whenever a bead is created under a parent, including a single follow-up bead added later. Without it, `bd create` merges the parent's labels into the child's, and a bead that ends up with two `agent:` or two `effort:` values is one `/iwol:beads-implement` has to stop on rather than guess through.

## Step 4 — Check the structure before writing the beads

Every later step trusts this decomposition, and nobody reviews it bead by bead, so check its structure with a script before spending effort on bead text. Write the draft as JSON to a file outside the repository, such as one `mktemp` makes:

```json
{
  "criteria": [{"id": "AC-1", "text": "<the criterion>", "check": "test"}],
  "generated": ["<each generated file the config lists>"],
  "beads": [
    {"key": "1.1", "title": "<title>", "wave": 1,
     "labels": ["agent:sonnet", "effort:low", "code-change"],
     "covers": ["AC-1"], "after": [], "touches": ["<file or shared surface>"]}
  ]
}
```

`key` is your own handle for a bead: its wave, then a number. `after` lists the keys of the beads it depends on. `touches` lists the files or shared surfaces you expect the bead to edit, taken from the plan's file-by-file changes. It exists only for this check and never goes into a bead, where Step 5's WHAT-not-HOW rule still holds.

Run `python3 <this skill's folder>/scripts/coverage.py draft <file>`. It prints each criterion with the beads that cover it, then the gaps: a criterion no bead covers, a bead that depends on a sibling or on a later wave, two beads in one wave that touch the same file, a missing or doubled label, a skipped wave.

- **No gaps:** carry on to Step 5 without asking anything. A clean decomposition gets no extra question.
- **A gap in the decomposition** (labels, order, a collision): fix the draft and run the script again.
- **A gap in the plan** (a criterion that nothing in the plan's changes would deliver, or two that can't both hold): stop and ask the user, as Step 1 says. Don't invent a bead the plan doesn't describe just to make the report pass.

The report's *Check* lines aren't gaps: read them, and act on the ones that are real. If `python3` isn't installed, make the same checks by reading the draft, and say in the summary that the script didn't run.

## Step 5 — Write the beads

### Shape

A bead opens with **the problem**, then says **what to build**, then pins down **defaults and non-goals**.

A bead that opens with a stack of "must" clauses is a spec fragment, not a task. The worker can satisfy every clause in it and still build the wrong thing, because nobody told them what it is *for*. Lead with the situation and the goal; the constraints land afterwards, once the worker knows what they are constraining.

### Self-contained

The description carries the goal, the why, the constraints, and whatever background from the plan and the discussion the worker needs. Never write "as discussed", "per the plan", "see the epic", or anything else that points at context the worker cannot see. If a decision was made upstream and the worker needs it, restate it in full inside the bead.

### WHAT and WHY, never HOW

No code blocks. No dictated file names, function signatures, or directory layouts. The worker decides the implementation — that is the entire reason for handing over a problem instead of a transcription. Describe the outcome and the boundaries; leave the route to the worker.

Where the plan has genuinely already settled an implementation detail (a library choice, a data contract, a naming convention that must match something else), state it as a constraint in prose, not as a snippet to copy.

### No execution mode

Every wave runs in a worktree of its own, which `/iwol:beads-implement` creates and enters before dispatching anything (its *Branch and worktree names*). The workers start there, so a bead never needs to say where the work runs: do not mention worktrees, branches or the main checkout in the beads at all.

### Titles

Short, action-oriented, specific. A reader scanning a list of titles should be able to tell the beads apart.

### Acceptance criteria

State how to tell the bead is done in observable terms — what a human or a test can actually check. "The code is correct" is not acceptance criteria. "Submitting the form with an expired token returns a 401 and the user is redirected to sign-in" is.

Restate there each plan criterion the bead covers, in full and in the bead's own terms, without its number: the worker can't see the plan, so `AC-3` would mean nothing to it.

### Hard requirements and exceptions

State them explicitly, in prose. Do not illustrate them with examples — the worker does not need examples, and examples tend to get implemented literally.

### Shared code

A bead often has to leave shared code alone, because its siblings use it too: a UI kit, a data layer, layouts, navigation. When it must, word the rule this way: don't edit shared code; if you need something there, say so in your report and don't build a local copy. Never tell the worker to build what's missing locally. A local copy works on one screen, leaves the gap or the bug in the shared code for every other screen, and drifts from the other copies. If a bead can't meet its acceptance criteria without a change to shared code, that change is its own bead in an earlier wave (see Step 2).

### Manual testing instructions

Every bead includes manual testing instructions to be displayed to the user when the work is completed. Write them as steps the user performs themselves — where to go, what to do, what they should see. Assume the user is not the person who wrote the code.

### Automated acceptance tests

Only when the config's `Acceptance check:` line names a command. A config with no such line, or with `none`, skips this subsection, and the beads are written as above.

The acceptance check runs tests that exercise behaviour from outside the code, the way a person following the manual testing instructions would. `/iwol:beads-implement` runs it when it verifies a wave, and an unattended run (`/iwol:beads-run`) relies on it where nobody is there to click through the steps. A test nobody asked for doesn't get written, so ask for them in the bead:

- For every `code-change` bead whose result someone could observe, say that each acceptance criterion is to be covered by an automated acceptance test, run by the repository's acceptance check, and that these tests are part of the bead's own work and files. A plan criterion's check (`test`, `manual` or `CI`) doesn't decide this: it says what evidence `/iwol:beads-summarize-and-test` looks for, and a `test` criterion can be shown by a narrower test. Ask for an acceptance test wherever the outcome can be observed from outside the code. Say where the repository documents how such tests are written, when the config's line gives a place: the worker can't see the config.
- Name any criterion that can't be checked that way, and why, such as one that needs a person's eyes or a real device, so the worker doesn't write a test that only pretends to check it. The bead's manual testing instructions still cover it.
- Keep it to WHAT. Say what each test has to prove, never its file, its name or its code.
- A test harness several beads need, such as fixtures, seeded data or a stand-in for an outside service, is a shared capability: its own bead in an earlier wave (Step 2). Otherwise each bead builds its own, in files that collide or drift.

The tests add to the manual testing instructions and never replace them. The tests count towards the bead's size (Step 2), so a bead near 1,000 changed lines before its tests needs splitting.

## Step 6 — Check the beads, create them, and hand over

Before creating anything, reread each bead cold, as if you had never seen the plan. Step 4's script has checked the labels, the order and the files you listed; this reread is for what only a reader can judge:

- Could you start work on this with only this text? If not, what is missing?
- Does it open with a problem, or with a wall of requirements?
- Has any HOW leaked in — a filename, a snippet, a signature?
- Are the acceptance criteria observable, and do they restate each plan criterion the bead covers?
- Are there manual testing instructions?
- When the config names an acceptance check: does every `code-change` bead with something to observe ask for acceptance tests of its criteria, and name any criterion that can't be tested that way?
- Could it really run at the same instant as every sibling in its sub-epic — no shared files (docs included), no consumed outputs?
- Does it need a shared capability that a sibling also needs? If so, that capability is its own bead in an earlier wave, in a wave of its own if need be.
- If it must leave shared code alone, does it say to report what it needs there rather than build a local copy?
- Would its diff stay around 1,000 changed lines or fewer, tests included? If not, split it.

If the reread splits or moves a bead, update the draft and run Step 4's check again.

Then create the epic, its sub-epics and the beads in `bd`, each bead with its three labels and its `covers:` labels. Create the sub-epics in wave order, each titled `Wave <n> — <what the wave delivers>`: `bd` numbers them `<epic>.1`, `<epic>.2`, … in the order they're created, and that number is the order the user runs them in and the wave the later skills take a sub-epic to be. End the epic's description with the plan's criteria, one line each in exactly this form. The script and the later skills read them from there, on any machine, long after the uncommitted plan file is gone:

```
## Acceptance criteria
- AC-1 — <the criterion>. Check: test
- AC-2 — <the criterion>. Check: manual
```

Run `python3 <this skill's folder>/scripts/coverage.py epic <epic id>` to confirm that what `bd` stored matches the draft. It reads the beads' real labels and dependencies, so it catches a label inherited or mistyped on creation. Fix any gap it reports in `bd` before handing over.

Once the epic exists in `bd`, name the session `[<epic id>] decompose`. Rename it with the Claude desktop app's session-title tool (`set_session_title` with the session `self`; load it with ToolSearch if it's deferred). Where there's no such tool, as in the CLI, skip the rename without mentioning it. If the app asks the user to approve the new title, because they named the session themselves, leave it to them.

Then summarise for the user: the coverage report's first line (or that the plan had no criteria to check against), the epic, the sub-epics in order, and the beads under each with their labels and the criteria they cover — making clear that each sub-epic is one `/iwol:beads-implement` prompt whose beads all fan out at once, and that each bead later becomes its own PR. End with the first wave's command, to run in a new session started in the main checkout, as a lead-in line and the command in a `text` block with the real id:

```text
/iwol:beads-implement <epic id>.1
```
