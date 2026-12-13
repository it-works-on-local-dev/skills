---
name: beads-implement
description: Orchestrate the execution of a sub-epic of beads (work items) by fanning its child beads out to parallel sub-agents, then verifying all the results centrally. Use this skill whenever the user wants to build, run, execute, or implement beads — including phrases like "run phase 1", "implement this sub-epic", "execute these beads", "build out the beads", "kick off the sub-agents for this", or when they hand over a bead ID and ask for the work to be done. Also runs fix rounds (`fix <bead-id> …`) on beads with open findings, usually called by beads-ship. Always use this skill for bead execution — do not dispatch sub-agents or start implementing beads without it.
---

# Beads Implement

Orchestrate one sub-epic of a bead graph. Launch its child beads across parallel sub-agents — each seeing only its own bead — then verify every result yourself.

Two things define this role. First, **you write no implementation code.** Your job is dispatch, sequencing, and verification. Second, **all verification is yours alone.** Sub-agents produce artifacts; they do not get to grade their own work. An agent that just wrote a change is the worst possible judge of whether it broke something, and an agent running tests in its own sandbox tells you nothing about the state of the repo after every wave lands together.

This skill stops at verified, uncommitted work. Committing, the pull requests (one per bead), review rounds, merging and closing the wave belong to `/iwol:beads-ship`.

Read `.claude/iwol-config.md` first. It holds everything specific to this repository: check commands, generated files, local services, the PR reviewer and merge rules. If it's missing, stop and ask the user to run `/iwol:setup`, which creates it, giving the command in a `text` block.

In these steps, `main` means the base branch the config names, and `origin/main` means that branch on `origin`.

Every piece of `bd` state this skill writes or reads (comments, labels, statuses) is defined once, for all four beads skills, in `../beads-ship/state-formats.md`. The steps give inline the one-line forms a wave run writes, exactly as that file does, and name its section for anything else; read a section only when a step names it.

## Step 0 — Require the bead ID (hard stop)

This skill operates on a specific bead ID.

If no bead ID is present in the conversation, **stop immediately**. Do not guess, do not list beads and pick a plausible-looking one, do not start from the top of the graph, and do not begin dispatching anything. Tell the user plainly that a bead ID is required and ask for it. Then end the turn and wait.

If the ID is given but does not resolve to a real bead, say so and stop. Executing the wrong branch of the graph is far more expensive to undo than asking.

If the args end with `unattended`, read **Unattended mode** below before going any further: it says whether the mode is on, and what changes when it is. Leave the word out of the ID and the bead list.

If the args start with `fix`, this is a fix round: read `fix-mode.md`, next to this file, and follow it instead of the steps below.

## Step 1 — Resolve and select

Load the bead and check what kind of node it is:

- **Sub-epic** — run its children. This is the normal case.
- **Epic** — stop. List its sub-epics and ask the user which one to run. An epic is a whole plan; running it wholesale defeats the phase-by-phase model the decomposition was built for.
- **Leaf bead** — run just that one.

Waves run strictly in order, and a wave is finished only when every bead's PR has merged and its sub-epic is closed. If an earlier sub-epic of the same epic isn't closed yet, stop and say which one: its PRs probably haven't all merged.

Then name the session `[<id>] implement`, where `<id>` is the ID this run was given: the sub-epic, or a leaf bead. Rename it with the Claude desktop app's session-title tool (`set_session_title` with the session `self`; load it with ToolSearch if it's deferred). Where there's no such tool, as in the CLI, skip the rename without mentioning it. If the app asks the user to approve the new title, because they named the session themselves, leave it to them.

Every wave runs in its own worktree, named as in *Branch and worktree names* below, wherever the session started; the main checkout's branch is never switched. Create, enter and prepare it as `../implement/worktrees.md` says (read it first), before dispatching anything. For a leaf bead, use its sub-epic's branch and worktree.

- **The wave's branch already exists** (`git branch --list 'feature/<sub-epic-id>-*'`): this is a re-run (after a blocked bead, a usage limit, or in a new session). Enter the wave's worktree as *Entering one* says, which also covers a worktree left on a bead branch. If the branch isn't checked out anywhere and the wave's worktree doesn't exist, create it on the branch (*Creating one*, without `-b`) and enter that. A wave started before waves had their own worktrees may be checked out in the main checkout: then run there, and if this session isn't there, stop and tell the user to run from the main checkout, giving the command in a `text` block with the real id. Carry on with the beads that aren't closed, except those open only because of an open finding: a `Finding [` comment with no later comment starting `Resolved`, `Deferred` or `Declined` followed by that finding's id (*Open findings* in `../beads-ship/state-formats.md`). Testing or review reopened those, and they're fixed through `/iwol:beads-ship`'s fix round, not implemented again. A `blocked` bead the user has since sorted out is run again here.
- **Otherwise,** create the wave's worktree on a new branch from `origin/main` (*Creating one*): `git worktree add "<main checkout>/.claude/worktrees/<sub-epic-id>-<title>" -b feature/<sub-epic-id>-<title> origin/main`. Enter it, and prepare it as the config's `Worktree setup:` line says (nothing when it's `none`). Uncommitted changes in the folder the session started in stay there, and aren't part of the wave.

Entering the worktree is what makes the wave run there: sub-agents start in the session's folder, so once the session is in the wave's worktree, every bead's edits land there. Git lets a branch be checked out in only one worktree, so every later session for this wave (`/iwol:beads-summarize-and-test`, `/iwol:beads-ship`) enters the same worktree. The wave branch stays local. `/iwol:beads-ship` later splits it into one branch and PR per bead, using the file lists recorded in Step 4, and removes the wave's worktree once every PR has merged.

### Branch and worktree names

- **Branches:** `feature/<bead-id>-<title>`. For a wave's branch, `<bead-id>` is the sub-epic's ID.
- **Worktrees:** `<bead-id>-<title>`, under `.claude/worktrees/` (git-ignored in this repo), for any worktree made for a wave or a bead. Work that isn't a wave gets `<prefix>-<description>` from `/iwol:implement` (see `../implement/worktrees.md`). Worktrees the desktop app makes for its own sessions keep the app's names.
- **`<title>`** is the bead's title in lowercase, with every run of characters other than a–z and 0–9 turned into one hyphen, no hyphen at either end, and cut at a hyphen to 40 characters or fewer. For a sub-epic, leave out the leading `Wave <n> —`.
- **Examples:**
  - wave `acme-v1.6`, "Wave 6 — Group data and balances": branch `feature/acme-v1.6-group-data-and-balances`, worktree `.claude/worktrees/acme-v1.6-group-data-and-balances`;
  - bead `acme-v1.6.2`, "Build the web link session layer: server loading": branch `feature/acme-v1.6.2-build-the-web-link-session-layer-server`.
- **Find branches by ID**, never by working out the title again: a title can change after its branch exists. The wave branch is `git branch --list 'feature/<sub-epic-id>-*'`, which doesn't match its beads' branches; a bead branch is its PR's `headRefName`.

## Step 2 — Build the wave

A bead is runnable only when all of its dependencies are closed. Group the currently runnable beads into a wave.

Then check the wave for collisions: **never put two beads that edit the same files into one wave.** Docs count too. The only exceptions are the generated files the config lists, which tooling rebuilds. Parallel agents writing the same surface produce work that looks fine individually and is broken together.

Where you find a likely collision, stop before dispatching. Tell the user which beads would share which file, and suggest moving one of them to the next wave (`bd update <id> --parent <next sub-epic>`, plus `bd dep add` on the other bead). Don't run the pair one after the other inside the wave. Each bead becomes its own PR, and the second bead's changes would sit on top of the first's, so its PR couldn't stand alone on `main`.

## Step 3 — Dispatch, one sub-agent per bead

When the wave starts, set its sub-epic to `in_progress` (`bd update <sub-epic> --status in_progress`). It stays that way until `/iwol:beads-ship` closes it once every bead's PR has merged.

Before dispatching a bead, set its status to `in_progress` (e.g. `bd update <id> --status in_progress`). Do this for every bead in the wave as you pick it up, right before launching its sub-agent — it marks the bead as claimed for the duration of the run, not just planned.

### How a bead is dispatched

Hand each sub-agent **only its own bead's text** — its description, design, acceptance criteria, notes, and all of its comments (`bd comments <id>`). Comments carry owner decisions and findings deferred from earlier reviews, so they are part of the bead. No plan, no sibling beads, no access to this conversation. The beads were written to stand alone; treat that as a contract and do not paper over a weak bead by smuggling context in alongside it. If a bead genuinely cannot be executed on its own, that is a finding to report, not a gap to fill in silently.

Every dispatch follows the bead's `agent:` and `effort:` labels exactly as written. The labels encode a judgement made with full sight of the plan, and from inside a single bead's context any change to them is guesswork. So they bind the tool call itself, and nothing you notice about the task overrides them: not a task that looks simpler or costlier than its labels imply, nor a model that doesn't nominally support the effort. An `effort:xhigh` bead runs at `xhigh`, never rounded down to `high`, and an `agent:opus` bead runs on Opus, never on Sonnet (or the reverse).

- **One `Agent` call per bead, the whole wave in one message,** so the calls run concurrently. The `Agent` tool is the only way this skill dispatches, even when the invocation asks for a workflow (`- use a workflow`): everything after dispatch (the scope check on each diff, the once-per-wave format and refresh, central verification, re-dispatch, the shared-cause reporting) is judgement work this session does as results land, not something a script could run ahead of it.
- **Each call names the worker for both labels and passes the model:** `subagent_type: iwol:bead-<agent>-<effort>`, such as `iwol:bead-opus-xhigh`, and `model` set to the bead's `agent:` label. The worker definitions come from the `iwol` plugin, not from `.claude/agents/`, and they set the model and the effort. The `Agent` tool takes a `model` but has no effort parameter, so the definition is the only way to set effort. Every call carries both the `subagent_type` and the `model`: leaving out either, or dispatching to any other agent type, lets the tool auto-route the model or inherit a default.
- **Labels that can't be followed as written are a defect in the bead.** Stop and flag it to the user rather than guess a model or effort to fill the gap: a bead missing its `agent:` or `effort:` label; a pair the plugin doesn't ship (it ships `opus` and `sonnet`, each at `low`, `medium`, `high` and `xhigh`, so `effort:max`, `agent:haiku` or a typo is a defect); or more than one value from the same set, such as both `agent:opus` and `agent:sonnet`, or both `effort:low` and `effort:xhigh`. That last one commonly means the bead was created with `bd create --parent <epic>` without `--no-inherit-labels`, which silently merges the parent epic's own labels with whatever `--labels` passed. Ask the user which value to use: don't pick the "obviously right" one, and don't default to the parent epic's label on the theory that it's more authoritative.
- **A shipped pair with no definition in this session** means the `iwol` plugin isn't loaded. Stop and ask the user to run `/reload-plugins` or start a new session, giving the command in a `text` block. Don't create a definition file.

A bead's `covers:AC-<n>` labels aren't one of these sets: they record which of the plan's criteria the bead covers, a bead may carry several, and they play no part in dispatch. *Labels* in `../beads-ship/state-formats.md` defines every label set.

Honour the task-kind label:

- `code-change` — writes files
- `review-only` — produces findings, changes nothing
- `research` — produces notes
- `docs` — produces documentation
- `test-only` — touches tests only

### What to tell every sub-agent

- Meet the acceptance criteria by producing the required artifacts — code, docs, notes, review findings, or tests.
- **Do not run any tests, linters, type checks, e2e suites, builds, or other verification commands.**
- **Do not perform validation beyond making sure your own changes are internally consistent** — obvious syntax errors you can see at a glance, nothing more.
- Report in observable terms: what you did, which files you created, modified, or deleted, and any manual testing instructions you propose for the orchestrator to run.
- Leave all verification to the orchestrator.

## Step 4 — Run the wave and verify centrally

Launch the whole wave concurrently. Wait for all of it to finish before judging any of it — a bead that looks green in isolation can still be broken by what its sibling landed.

Then work through the wave in two parts. The first runs once for the whole wave, and again after each round of re-dispatches (see below); don't start the second until every item of the first is finished.

**For the whole wave**, in this order:

1. For each completed bead, collect its reported changes and its proposed manual testing instructions. If it said it needed something in code its bead leaves alone, record that on the bead, so later sessions can see it: `Needs outside this bead: <file:line> — <the change that code needs>` (defined under *`Needs outside this bead:`* in `../beads-ship/state-formats.md`).
2. **Rebuild generated files yourself** before verifying; sub-agents don't. For each generated file in the config whose inputs changed, run its rebuild command.
3. **Format and refresh the wave** once, after every bead of the wave has landed and before running any check: run the config's `Format:` command, then its `Format check:` command, then its `Post-wave refresh:` command, skipping each one the config gives as `none`. Files they change are accounted for in the beads' `Files:` comments like the rest of the wave's changes: a reformatted file belongs to the bead that changed it, and refreshed output follows the config's generated-files rules.
4. **Run all verification yourself**: the config's checks, plus anything else the repo has (tests, e2e, lint, type checks, build). When the full check stops at its first failure, the config's `Finding every failure:` line says how to see them all, so one run shows every bead's failures. That includes the config's `Acceptance check:` when it names a command, with the local services it needs started as the config says; a config with no such line, or with `none`, has no acceptance check to run.

**Then, for each completed bead:**

5. Record the bead's files in a comment: `Files: <path>, <path> (deleted), <path> (generated), …` (defined under *`Files:`* in `../beads-ship/state-formats.md`). List every file the bead created, modified or deleted, with paths from the repository root, taken from the sub-agent's report and checked against `git status` and `git diff`. Add the generated files it caused, marked `(generated)`: each one in the config whose inputs this bead changed. `/iwol:beads-ship` uses these lists to give each bead its own PR. If a non-generated file shows up in two beads' lists, say so in your report.
6. Close the bead only when both hold: every acceptance criterion is met in observable terms, *and* every verification command you ran passes. `bd` has no `done` status: done means closed. Close it with `bd close <id> --reason "<…>"`, the reason saying how its acceptance criteria were verified: the checks that passed, and any failure you accepted and why. `/iwol:beads-ship` copies the latest close reason into the bead's PR description (*Statuses* in `../beads-ship/state-formats.md`). Never close a bead past a silent failure.

On verification failure, keep the bead `in_progress` while you deal with it. Record what failed — the commands, the output, the files involved — and either re-dispatch with that context attached or flag it for a human if it looks like the bead itself is wrong. Wait for every re-dispatched agent in flight to finish, then run the whole-wave part again (items 1–4) once, before each re-dispatched bead's part (items 5–6), so their changes are rebuilt, formatted, refreshed and verified like the rest of the wave's. When you flag it, or it still fails after re-dispatching, set it to `blocked` (`bd update <id> --status blocked`). Add a blocked note saying what failed and what it needs, so it doesn't look like an agent is still working on it. *Blocked notes* in `../beads-ship/state-formats.md` defines the note; one of more than one line goes in from a file outside the worktree, as that file's *General rules* say.

### Re-dispatching: start new agents, don't resume old ones

Resuming a sub-agent with `SendMessage` replays its whole transcript, and by the end of a wave that is 150k–650k tokens. Once the prompt cache has expired, every resume rewrites all of it before any work starts. Resumes like this have made up over 90% of a wave's sub-agent cache writes during PR review.

- To re-dispatch, start a **new** agent of the bead's type (same `agent:` and `effort:` labels). Brief it with the bead's text and comments, the files the first agent changed, and the exact failure: commands, output and file:line.
- Resume the same agent only for a quick follow-up sent within a few minutes of its last turn, such as "also regenerate the types".
- If a usage limit cuts a sub-agent off, wait for the reset, then start a new agent with the bead's text and the files already changed (from `git status`). Don't resume the old one.

## Step 5 — Report

Beads in a sub-epic never depend on each other, so there's no second round inside it. Once every bead in the wave is closed or `blocked`, the run is over.

Leave the sub-epic `in_progress`, and don't commit. `/iwol:beads-ship` commits the work, opens one PR per bead, and closes the sub-epic when they have all merged.

Then report:

- What completed.
- What is blocked, and why.
- Anything a sub-agent said it needed in code its bead leaves alone (shared code, or another bead's files), with the change that code needs.
- The full set of verification and manual testing steps you ran across the whole sub-epic, with their results.
- The next step, in a new session. Give it as a lead-in line and the command in a `text` block with the real id, so the user gets a Copy button:

  ```text
  /iwol:beads-summarize-and-test <sub-epic id>
  ```

## Unattended mode

Only when `/iwol:beads-run` ran this skill with `unattended` as the last word of its args. Read `../beads-run/unattended.md` first: it says when the mode is on, how a question becomes a `Needs a person` comment, and what never changes. If it says the mode is off, do what it says for that case: run this skill attended, or, when `/iwol:beads-run` started it, do none of its work and end with the result line. Nothing else in this section applies then.

With the mode on, everything above applies as written, except:

- **The session keeps its name.** Step 1 doesn't rename it; `/iwol:beads-run` named it.
- **Every stop before dispatch still stops, with its question recorded.** A likely collision (Step 2), a bead with a missing, conflicting or unshipped label, an earlier sub-epic that isn't closed, or an epic: record it as `unattended.md` says, on the bead it's about or on the sub-epic, dispatch nothing, and end the stage. An ID that doesn't resolve has no bead to record it on: give it in the result line. Don't move a bead to another wave, pick a label, or run a colliding pair in turn to keep the wave going: each of those is the decision the stop exists to ask for.
- **A bead that fails verification** is handled as Step 4 says: re-dispatch, then `blocked` with its comment. That already needs nobody's answer. A blocked bead ends the wave's unattended run, since it waits for a person.
- **The report (Step 5)** leaves out the next command for a new session. End it with the result line `unattended.md` gives: `Unattended result: done` when every bead of the wave is closed or open only for an open finding, which Step 1 leaves to `/iwol:beads-ship`'s fix round, otherwise `Unattended result: stopped — <each blocked bead and why, or the question recorded>`.
- **Fix mode** (`fix-mode.md`) changes nothing: it already reports to its caller instead of asking, and takes no `unattended` word. `/iwol:beads-ship`'s own *Unattended mode* says what a run does with what fix mode reports.

## Non-goals

- Don't start beads outside this sub-epic.
- Don't edit a bead's description to make it pass. If a bead is wrong, say so.
- Don't collapse multiple beads into a single sub-agent, even when they look adjacent.
- Don't delegate test execution, linting, type checking, e2e, or builds to sub-agents under any framing. Verification is yours.
- Don't commit, push, open or update PRs, or close the sub-epic. That's `/iwol:beads-ship`.
- Don't resume a sub-agent after a long gap or a usage-limit cutoff. Start a new one.
- Don't accept a fix that works around a cause outside its bead's files or copies shared logic. The cause gets reported, and fixed once where it lives.
