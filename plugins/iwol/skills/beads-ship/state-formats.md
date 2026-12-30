# Beads state formats

Read a section of this file when a step writes or reads a piece of `bd` state (a comment, a label, a status, an epic's criteria lines) whose exact form the skill doesn't spell out. Read only that section, which the contents list finds; a run rarely needs the whole file.

The four beads skills share no conversation: each session rebuilds its picture from `bd` and git, so a format one skill writes and another reads must be the same in both. The skills say when to write each piece; this file says what it looks like, who reads it and what it means.

## Contents

1. General rules
2. Structure: epic, waves and beads
3. Labels
4. Acceptance criteria lines
5. Statuses
6. External ref
7. Comments on a bead: `Files:`, `Needs outside this bead:`, `Finding`, open findings, `Resolved`, `Deferred` and `Declined`, `Deferred from`, `Cause for`, `Waits for`, `Merged in PR`, `Review retried`, blocked notes
8. Comments on a sub-epic: `Ship session`, `Manual test plan`, a step's current result, `Re-test needed`, `Re-tested`, the refresh comments
9. Comments on the epic: `Retrospective`
10. Comments an unattended run adds
11. Not stored in bd

## General rules

- **A comment's prefix starts its first line**, exactly as written here, because readers find comments by how they start. Text in `<angle brackets>` is a placeholder; the rest is literal, capitals and the em dash `—` included.
- **Later means added later**, by `created_at` in `bd comments <id> --json`, never by a date in the text. The latest comment of a kind is the current one.
- **Comments are never edited.** A change of state is a new comment: an outcome after a finding, a new plan after an old one, another `Files:` comment.
- **Descriptions aren't state.** Once a bead exists, nothing edits its description: it's the worker's contract, and changing it to make a bead pass hides what went wrong. The epic's criteria lines are the one part of a description a later skill reads.
- **A comment of more than one line goes in from a file**, `bd comments add <id> -f <file>`, with the file outside the worktree (`mktemp` makes one): a file inside it shows up as a change no bead lists.
- **A finding's id** is the first 8 characters of its comment's `id` in `bd comments <bead-id> --json`, such as `7365d1ac`. Every comment that names a finding uses it. Match ids on their first 8 characters, so a full id, as some older plans give, still matches.
- **Workers read comments.** beads-implement hands each worker its bead's description and all its comments, so write each comment for someone who has seen nothing else.

## Structure: epic, waves and beads

- **The epic** is the whole plan.
- **Sub-epics** are its waves. beads-decompose-plan creates them in wave order, so `bd` numbers them `<epic>.1`, `<epic>.2`, … and the user runs them in that order; `coverage.py` orders waves by the number after the last dot of the sub-epic's id. A sub-epic's title is `Wave <n> — <what the wave delivers>`, as in `Wave 6 — Group data and balances`; branch and worktree names leave the `Wave <n> — ` prefix out, and a title without it is used whole.
- **Beads** are children of a sub-epic. A bead's wave is its parent, never read from its id: a bead moved to another wave (`bd update <id> --parent <sub-epic>`) keeps its old id.
- **Dependencies** (`bd dep add`, type `blocks`) point only at beads in earlier waves, because a wave's beads all run at once. `coverage.py` reports any that don't.
- **Repair beads** are beads beads-ship adds under a sub-epic after decomposition, to fix a shared cause or a red `main`. No label marks one: it's the bead whose first comment is a `Finding`, which beads-ship creates it with. A decomposed bead's first comment is never a `Finding`: it's one beads-implement writes (`Files:`, `Needs outside this bead:` or a blocked note), or a `Deferred from` that beads-ship put on a later wave's bead before its wave ran.

## Labels

Every bead under a sub-epic has exactly one label from each of the first three sets, and any number of `covers:` labels.

| Label | Values | Means |
| --- | --- | --- |
| Agent fit | `agent:sonnet`, `agent:opus` | the worker's model: Sonnet for junior-to-mid work, Opus for senior work |
| Effort | `effort:low`, `effort:medium`, `effort:high`, `effort:xhigh` | what it takes to finish the bead cleanly, not just to get it working |
| Task kind | `code-change`, `review-only`, `research`, `docs`, `test-only` | what the bead produces; any bead that writes files is `code-change` when in doubt |
| Criteria covered | `covers:AC-<n>`, one per criterion | the bead completes that criterion of the epic |

Example: `agent:opus`, `effort:high`, `code-change`, `covers:AC-2`, `covers:AC-5`.

- **Written by** beads-decompose-plan. beads-ship gives a repair bead `agent:`, `effort:` and `code-change`, and a follow-up bead in a later wave `agent:`, `effort:` and a kind.
- **Read by** beads-implement, which dispatches each bead to the worker `iwol:bead-<agent>-<effort>` with `model` set to the `agent:` value, and honours the kind; beads-ship, which proposes a conventional-commit PR type from the kind (`docs:` for `docs`, `test:` for `test-only`, `feat:` or `fix:` for `code-change`); and `coverage.py`, which reads `covers:` and reports a missing, doubled or unknown label on any bead that isn't closed.
- **Create every bead under a parent with `--no-inherit-labels`** as well as `--labels`. Without it, `bd create` merges in the parent's labels. A missing or doubled `agent:` or `effort:` label, or a pair the plugin ships no worker for, is a defect in the bead: beads-implement stops and asks rather than guess. `coverage.py` reports a missing or doubled label of any of the three sets.
- **`covers:AC-<n>`** names an epic criterion whose outcome can be observed once this bead is done: the bead in the last wave an outcome needs, or each bead of one wave that delivers part of it. A bead that only prepares the ground covers nothing. Workers never see labels, so a bead also restates in its own words each criterion it covers. `covers:` plays no part in dispatch. One naming a criterion the epic doesn't list is a gap in `coverage.py`'s report.

## Acceptance criteria lines

The epic's description ends with the plan's criteria, one line each:

```
## Acceptance criteria
- AC-<n> — <the criterion>. Check: <test, manual or CI>
```

Example:

```
## Acceptance criteria
- AC-1 — `GET /api/orders/export` returns the signed-in user's orders as CSV with a header row. Check: test
- AC-2 — Exporting more than 10,000 orders returns a 413 with a message asking the user to narrow the date range. Check: test
```

- **Written by** beads-decompose-plan, numbered as the plan numbers them (`/iwol:grill-me` writes `AC-1`, `AC-2`, …). They live in `bd` because the plan file is usually uncommitted, and later skills need the criteria on any machine long after it's gone.
- **Read by** `coverage.py`, which beads-decompose-plan runs (`epic`) to check what `bd` stored, and beads-summarize-and-test runs (`wave`) to find the criteria a wave must meet; it then judges each in the code.
- **The check method** says what evidence to look for: `test`, a test that would fail without the behaviour; `CI`, the check that covers it; `manual`, a manual test step that exercises it.
- `coverage.py` reads every line of the description shaped like a criterion, not only those under the heading. It tolerates `*` for `-`, a bold id, `–`, `-` or `:` for the em dash, any case in the method, and a final period. Write the exact form above, and no other line starting `- AC-<n>`: it would count as a criterion too, and an id listed twice is a gap.
- An epic with no such lines, such as one decomposed before criteria were numbered, has nothing to check coverage against: `coverage.py` says so, and the skills skip the criteria check and say they did.

## Statuses

`bd` has no `done` status: where the skills say done, they mean closed.

| Status | On | Set by, and when |
| --- | --- | --- |
| `in_progress` | sub-epic | beads-implement, when the wave starts, until beads-ship closes it |
| `in_progress` | bead | beads-implement, just before dispatching it, and in fix mode; it stays so while a failure is dealt with, and while fix mode leaves a finding open for a cause outside the bead's files |
| `blocked` | bead | beads-implement, when verification still fails after a re-dispatch or it flags the bead for a human, with a blocked note. It gets no PR and the wave can't close until the user sorts it out; beads-implement then runs it again. |
| closed | bead | beads-implement, once every acceptance criterion is met in observable terms and every check it ran passes, or the close reason names the failure it accepts and why; fix mode, once none of its findings is open; beads-ship, when it was reopened only for findings now all resolved, deferred or declined |
| closed | sub-epic | beads-ship, once every bead's PR, and the wave's refresh PR if it needs one, has merged and CI on `main` has passed with them, where there's CI. beads-implement starts no wave while an earlier one is open. |

- **A bead's close reason** says how its acceptance criteria were verified: the checks that passed, and any failure accepted and why. Fix mode's says the same after its fixes. beads-ship copies the latest into the bead's PR description.
- **The sub-epic's close reason** is `All bead PRs merged: #<n>, #<n>, …. <one line on verification and manual testing>`, with refresh PRs after the bead PRs as `refresh #<n>`.
- **A closed bead is reopened** (`bd reopen <id> --reason "<reason>"`) when a finding shows its work isn't right, so that `bd` doesn't show it as done and beads-ship doesn't open a PR for it or merge it. No skill parses the reason.
  - beads-summarize-and-test, on a failed step, and beads-ship, on a failed re-test: `Manual test step <step> failed: <one-line summary>`. beads-summarize-and-test, on a codebase-check mismatch: the finding's one-line summary.
  - beads-implement's fix mode, before fixing a closed bead: `Fix round: <k> open findings`, then `in_progress`.
  - A finding from beads-ship's triage goes on without reopening the bead: the same run's fix round reopens it.
- **A bead open only because of findings** isn't built again when beads-implement re-runs its wave: its findings go through beads-ship's fix round. beads-summarize-and-test still counts its work as done, and mentions the findings.

## External ref

```
gh-<n>
```

The bead's PR number, such as `gh-142`, set with `bd update <bead-id> --external-ref gh-<n>`.

- **Written by** beads-ship when it opens the bead's PR, or finds one on the bead's branch that no ref records.
- **Read by** beads-ship, to find each bead's PR; the bead's branch is the PR's `headRefName`. The refresh PR has no bead, so a sub-epic comment records it instead.

## Comments on a bead

### `Files:`

```
Files: <path>, <path> (deleted), <path> (generated), …
```

Example: `Files: src/api/orders.js, src/api/orders.test.js, src/api/legacy-export.js (deleted), src/routeTree.gen.ts (generated)`

- Paths are from the repository root. `(deleted)` marks a file the bead deleted; `(generated)` a generated file the config lists, whose inputs the bead changed.
- **Written by** beads-implement for each completed bead, from the worker's report checked against `git status` and `git diff`, and in fix mode for files a fix created, deleted or regenerated that no `Files:` comment lists yet. beads-ship writes one on a repair bead, listing the shared files it needs.
- **Read by** beads-implement's fix mode, where a fix may change only these files plus new ones it creates; and by beads-ship, to stage the wave's commit, to tell who owns each file, to copy each bead's files onto its branch, and to spot a PR missing a change from the wave branch.
- A bead's files are the union of its `Files:` comments. It owns them only while its PR hasn't merged; then they're on `main`, and a later bead, such as a repair bead, can take them over. A file in no open bead's list is shared code no bead owns. A non-generated file in two open beads' lists is split by hunk: beads-implement reports it, and beads-ship gives each bead branch only its own hunks. Generated files are never copied; they're rebuilt where the config's Ships column says.

### `Needs outside this bead:`

```
Needs outside this bead: <file:line> — <the change that code needs>
```

Example: `Needs outside this bead: src/ui/Sheet.tsx:88 — a scrollable body for content taller than the screen`

- **Written by** beads-implement, when a worker reports needing a change in code its bead leaves alone (shared code, or another bead's file) instead of building a local copy.
- **Read by** beads-ship's *Shared causes*, as a sign that findings may share a cause, and by the retrospective.

### `Finding`

```
Finding [<source>]: <one-line summary>
Where: <file:line, or screen and URL>
Expected: <what should happen>
Actual: <what happens>
Re-test: Step <step> — <title>: start <URL, or device and screen or deep link>; setup <what to do first, or "none">; <action>; <expected result>
Context: <where it came from>
```

`Re-test:` is the manual test step to run again after the fix: its line from the latest `Manual test plan`, without the bead list and result, written out so the fix's worker, who sees only the bead, can reproduce the problem. It's `none` when no step covers the finding. A finding several steps cover has one `Re-test:` line per step. An older `Re-test:` that names only the step, such as `Re-test: Step 3`, still counts.

| Source | Written by | `Context:` |
| --- | --- | --- |
| `manual test, step <k> of <total>`, or `manual test, step <g>.<k>` in a plan with groups | beads-summarize-and-test, for a failed step; beads-ship, for a failed re-test | `manual test session <date>` |
| `codebase check` | beads-summarize-and-test, for a claim the code doesn't match or a criterion not met | `manual test session <date>` |
| `review by <login>, PR #<n>` | beads-ship, for a triage Fix item from the reviewer or a person | the URL of the thread, review body or PR comment |
| `CI, PR #<n>` | beads-ship, for a triage Fix item | the CI run's URL |
| `CI, main` | beads-ship, on the repair bead it creates when the merged wave breaks `main` | the CI run's URL |

Example:

```
Finding [manual test, step 2.3]: a saved price shows the old value again for a moment
Where: Review items screen, http://localhost:5173/review
Expected: the row keeps the new price after tapping Save
Actual: the old price shows for about a second, then the new one
Re-test: Step 2.3 — Change an item's price: start http://localhost:5173/review; setup seeded three items with SQL; tap Edit on the first row, type 12.50 in Price, tap Save; the row shows 12.50 straight away
Context: manual test session 2026-12-10
```

- **It goes on the bead at fault:** for a step covering several beads, the one whose files most likely are, or the one the user names; for a triage item, the bead of the PR it's on.
- **A step's number** is the plan's: `step 3 of 6` names the plan's step `3`.
- **The source runs to the `]:` that ends it**, since a login such as `reviewer[bot]` has brackets of its own.
- **A criterion's finding** starts its summary with the criterion's id and verdict, `missing`, `partial` or `contradicted`, as in `Finding [codebase check]: AC-3 partial: the 413 carries no message`. Its `Re-test:` is `none` unless a test step covers it.
- **A repair bead's finding** stands in for the findings and items it replaces. Its `Re-test:` lines cover all their steps, its `Context:` lists them all, `moved here from <bead-id> (<finding id>)` for a finding and the URL for a triage item, separated by commas, and it takes the first one's source.
- **A split finding** becomes one finding per bead. The original bead's part keeps its `Context:`; the other bead's gets `Context: split from <bead-id> (<finding id>)`, so nothing on its PR answers an item on the original's PR.
- **A `Context:` URL is an item on GitHub that waits for this finding**, and the PR can't merge until it's answered. A fix is answered once it's pushed to the PR. A deferral or decline is answered as soon as the owner agrees: on a thread, by a reply and a resolution (beads-ship's *Every thread gets a reply and a resolution*); on a review body or PR comment, by a footer-signed PR comment that links it. Bead comments alone leave it unanswered, and the next run would triage it again.
- **Read by** beads-implement, whose fix mode fixes open findings; beads-summarize-and-test, which counts a bead reopened for an open `manual test` or `codebase check` finding as done work, and takes a `manual test` finding as its step's fail; beads-ship, which sends open findings to the fix round, merges no PR whose bead has one, picks re-test steps from `Re-test:`, and answers the `Context:` item; and the retrospective, which counts them by source.

### Open findings

A finding is **open** until a later comment on the same bead starts `Resolved <finding id>`, `Deferred <finding id>` or `Declined <finding id>`. Match the id, not just the word: a bead can carry several findings, and closing one says nothing about the rest. A finding's id is the first 8 characters of its comment's `id` in `bd comments <bead-id> --json` (*General rules*).

A bead with an open finding isn't finished, whatever its status, and its PR can't merge. beads-ship's fix round sends the open findings of each bead that isn't `blocked` to beads-implement's fix mode, which leaves alone a bead that has none.

### `Resolved`, `Deferred` and `Declined`

```
Resolved <finding id>: <what changed>. Verified with <commands>.
Deferred <finding id>: to <bead-id>, <reason>
Deferred <finding id>: split into <finding id>, <finding id>, …
Declined <finding id>: <reason>
```

Examples:

```
Resolved 7365d1ac: the Save handler keeps the edited value until the server replies. Verified with npm test, npm run lint.
Deferred 0635f76c: to acme-v1.7.2, the export screen is rebuilt there and the label goes with it
Deferred 99a8e8fa: to acme-v1.6.5, shared cause in src/ui/Sheet.tsx
Deferred e564cc09: split into 28256106, 9c1d2e3f
Declined c8e67bd2: owner's decision, the strict date format is deliberate
```

- **`Resolved`** is written by beads-implement's fix mode, only for a finding fixed and verified.
- **`Deferred` and `Declined`** are written by beads-ship, only with the owner's agreement, since they're the owner's decisions. A deferral to a repair bead gives the reason `shared cause in <file>`. A decline cites the owner's decision or the review rule.
- **The split form** closes a finding split into one per bead, so only the new ones stay open. It isn't a deferral to a later bead: don't list or count it as one.
- **What can't be deferred or declined.** A `CI, main` finding can be neither: `main` is broken, and the wave can't close until it's green. A `CI, PR #<n>` finding can't be declined, since a failing check blocks the merge, nor deferred to a later wave, since its PR could never merge and that wave could never start. Within the wave it can go to a repair bead or be split, and its bead then gets a `Waits for`.
- **After an outcome**, a bead reopened only for findings that are now all closed is closed again. A deferral also puts a `Deferred from` comment on the bead it goes to, unless that's a repair bead, whose finding stands in for it.
- **Read by** all three skills through the open-finding rule; by beads-ship, which lists a bead's findings deferred to later beads in its PR description and the wave's close report; and by the retrospective.

### `Deferred from`

```
Deferred from <origin>: <what to change and why>
```

`<origin>` is the `<bead-id>` a finding was deferred from, or `PR #<n> review` for a review item deferred straight from triage, which also gives the thread's URL.

Example: `Deferred from PR #142 review: the export button should read "Download CSV", the wording support's docs use. https://github.com/acme/app/pull/142#discussion_r4343977918`

- **On** the bead the work goes to. **Written by** beads-ship.
- **Read by** no skill: it reaches that bead's worker as part of the bead, so it must stand alone. The worker never sees the PR or the earlier bead.

### `Cause for`

```
Cause for <finding id>: <file:line> — <the change that file needs>
```

Example: `Cause for 99a8e8fa: src/ui/Sheet.tsx:88 — the sheet's body has no maximum height, so tall content can't scroll`

- **Written by** beads-implement's fix mode, when a worker reports a finding's cause in a file outside its bead's files and the code bears it out. The finding stays open, the bead `in_progress`.
- **Read by** beads-ship. A finding with a `Cause for` has been through fix mode, so it goes back only if the owner asks. Otherwise it goes to a repair bead when the cause is in shared code no open bead owns, or to triage's undeclared-dependency choice when it's in another bead's file. beads-ship's *Shared causes* groups findings by it, and the retrospective reads it.

### `Waits for`

```
Waits for <bead-id>: <why>
```

`<why>` says what this bead's PR needs from the named bead's PR. A wait for a failing check names the check: `<check> fails on this cause`.

Examples:

```
Waits for acme-v1.6.2: needs the session loader that PR #141 adds
Waits for acme-v1.6.5: test / unit fails on this cause
```

- **On** the dependent bead. **Written by** beads-ship, when a split finding leaves one PR needing the other's code, and when a failing check's finding or item is deferred to a repair bead.
- **Read by** beads-ship. It syncs the PR with `main` once the named bead's PR has merged and the branch lacks it. Triage leaves out a failing check the comment names while that PR hasn't merged. The PR isn't ready to merge until the named bead's PR has merged and the branch contains its merge commit (from that bead's `Merged in PR`), and it isn't merged in the same run as that PR. The retrospective reads it too.
- **No comment cancels it:** it lapses once the branch contains the named bead's merge. Passing CI doesn't settle it, since a PR can pass without its prerequisite, as when its tests mock a runtime dependency.

### `Merged in PR`

```
Merged in PR #<n> as <merge sha>
```

Example: `Merged in PR #142 as 13d393dea1bf0ccdf77f231ec1a67dbeeccb6a37`

- `<merge sha>` is the full sha of the commit the merge made on `main`: the merge commit, or the squash commit under `Merge method: squash`, as `gh pr view <n> --json mergeCommit --jq .mergeCommit.oid` gives it.
- **Written by** beads-ship when it merges the bead's PR, or finds it merged with no such comment.
- **Read by** beads-ship: whether a dependent PR's branch has its prerequisite; which commits on `main` are the wave's own, when sorting a conflict or a failing check; whether the wave's refresh is done; and which CI run on `main` covers the wave's merges.

### `Review retried`

```
Review retried on PR #<n> at <head sha>
```

Example: `Review retried on PR #142 at 4f2a9c1e7b3d0a6f5c8e9d2b1a0f3e4d5c6b7a89`

- **On** the PR's bead, or the sub-epic for the refresh PR. **Written by** beads-ship each time it retries a review that didn't finish, retries the user OKs included.
- **Read by** beads-ship: a run doesn't wait for a retry, so this is how the next run knows one was made. On a head it names, only a failure after the latest one counts, and a run that finds one quoting no error, or an error a retry may fix, tells the user instead of retrying again. The retrospective reads it too.

### Blocked notes

No fixed prefix. When beads-implement sets a bead `blocked`, it adds a comment saying what failed (the commands, the output, the files) and what the bead needs, so it doesn't look as if an agent is still on it. beads-ship shows it to the user with the blocked bead, and the retrospective reads it.

## Comments on a sub-epic

### `Ship session`

```
Ship session <n>
```

- **Written by** beads-ship at the start of every run, even where the session can't be renamed: `<n>` is one more than the number of the sub-epic's comments starting `Ship session `. An answer within a run, or rereading the skill after a summary, adds none.
- **Read by** beads-ship, to number the run and name the session `[<sub-epic id>] ship-<n>`, and by the retrospective, which counts ship sessions.

### `Manual test plan`

```
Manual test plan (<date>)
<notes, if any, such as setup several steps share>
Group <g> of <G> — <title>
Step <step> — <title> [<bead-id>, …]: start <URL, or device and screen or deep link>; setup <what to do first, or "none">; <action>; <expected> — <result>
…
Beads covered: <bead-id>, …
```

- **`<result>`** is `pass`, `pass (re-tested <date>)`, `fail (finding <finding id>)`, `blocked` or `not run`.
- **`<step>`** is a plain number (`3`) in a plan of one group, and `<g>.<k>` (`2.3`) in a plan with groups, which puts a `Group` line before each group. Numbers never change once saved, because findings and re-test comments name steps by them. A plain-numbered plan that gains a group keeps its numbers and numbers only the new group's steps `<g>.<k>`.
- **The bead list** names every bead whose behaviour the step depends on. **`Beads covered:`** lists every completed bead the plan accounts for, through a step or checked without one.
- Lines that start with none of `Step `, `Group ` and `Beads covered:` are notes; no skill parses them.
- `<date>`, here and in every comment below, is the day as `YYYY-MM-DD`.

Example:

```
Manual test plan (2026-12-10)
Group 1 of 2 — Review items
Step 1.1 — Open the review list [acme-v1.6.1]: start http://localhost:5173/review; setup seeded three items with SQL; open the page; three rows, newest first — pass
Step 1.2 — Change an item's price [acme-v1.6.1, acme-v1.6.2]: start http://localhost:5173/review; setup none; tap Edit on the first row, type 12.50 in Price, tap Save; the row shows 12.50 straight away — fail (finding 7365d1ac)
Group 2 of 2 — Export
Step 2.1 — Download the CSV [acme-v1.6.3]: start http://localhost:5173/orders; setup none; tap Download CSV; orders.csv downloads with a header row — not run
Beads covered: acme-v1.6.1, acme-v1.6.2, acme-v1.6.3, acme-v1.6.4
```

- **Written by** beads-summarize-and-test only, as a new comment each time: the first save, before the first step, with every step `not run`, and another whenever a session's testing ends, with the results so far. A step the session didn't run keeps its current result (see *A step's current result*).
- **Read by** beads-summarize-and-test, to carry on a split test; by beads-ship, to tell whether testing is finished, to build the re-test list, to take each re-test step's line, to tell from the bead lists which steps a fix touches, and to put each step's result in the PRs of the beads it names; and by the retrospective.
- beads-ship never saves a plan: it records re-test results only in `Re-tested` and `Finding` comments, so the plan's marks can be older than they are.
- **Older plans** still count. One with no `Beads covered:` line covers the beads its steps name. One saved before groups has plain numbers throughout.

### A step's current result

The newest of three, by when each was added:

1. its mark in the latest `Manual test plan`;
2. a later `Re-tested` comment on the sub-epic that names it: a pass;
3. a later `Finding [manual test, step <step>]` on one of the step's beads: a fail.

beads-summarize-and-test uses it to save a plan and to skip steps already re-tested; beads-ship, to tell a re-test why the step is back.

### `Re-test needed`

```
Re-test needed after <sha>: steps <step>, <step>, …
```

Example: `Re-test needed after d19a8f9: steps 2, 4, 6`

- `<sha>` is the fix round's commit on the wave branch; each `<step>` is numbered as the plan numbers it.
- **Written by** beads-ship after a fix round, for the steps its fixes touch: those the fixed findings' `Re-test:` lines name, and those whose bead lists name a bead the round changed.
- **Read by** beads-ship. Its re-test list is the steps named in `Re-test needed` comments, plus those the latest plan marks `blocked` or `not run`, less any a later `Re-tested` names. The retrospective reads it too.

### `Re-tested`

```
Re-tested <date>: steps <step>, <step>, … pass
Step <step> — run by the session: <what was observed>
Step <step> — automated by <test name>
```

Example: `Re-tested 2026-12-11: steps 2, 4, 6 pass`, with `Step 4 — run by the session: the cart showed 3 items and a total of $24.00` below it.

- It records passes only; a failed re-test is a `Finding` on the step's bead, which is reopened.
- **The lines below the first are optional.** beads-ship's attended re-test writes one for each step the session ran itself and passed (`session-run-re-test.md`), in the form that says how the step got its result. A step with no such line in an attended run's comment was passed by the user. No script reads these lines, and the first line names every step that passed, whoever ran it.
- **Written by** beads-ship after a re-test, for the steps that passed, even when others failed, so the re-test list leaves them out until a later fix touches them.
- **Read by** beads-ship, for its re-test list; by beads-summarize-and-test, which treats a step it names as passed: a continued test skips it, and a saved plan marks it `pass (re-tested <date>)`; and by the retrospective.

### Refresh comments

Only when the config ships a generated file `once per wave`.

```
Refresh PR #<n>
Refresh merged in PR #<n> as <merge sha>
Refresh not needed at <sha>
```

Examples: `Refresh PR #150`, `Refresh merged in PR #150 as 9b8e7d6c5f4a3b2c1d0e9f8a7b6c5d4e3f2a1b0c`, `Refresh not needed at 9b8e7d6c5f4a3b2c1d0e9f8a7b6c5d4e3f2a1b0c`.

- **`Refresh PR #<n>`**: the wave's refresh PR has opened, or an open one was found on the refresh branch. The latest names the refresh PR to follow.
- **`Refresh merged in PR #<n> as <merge sha>`**: the refresh PR has merged. In a wave that is still a one-bead wave, it also follows the bead PR's `Merged in PR` comment, with the same number and sha, when that merge changed the files shipped once per wave, since the bead's PR carried them.
- **`Refresh not needed at <sha>`**: rebuilding those files on `origin/main` at `<sha>` changed nothing.
- **The wave's refresh is done** once the latest `Refresh merged in PR` or `Refresh not needed` comment names a commit that contains every bead's `Merged in PR` commit (`git merge-base --is-ancestor <bead's merge sha> <sha>` for each). A bead PR that merges later, such as a repair bead's, needs another refresh.
- **Written and read by** beads-ship: to follow the refresh PR, to decide when to open one and when the wave can close, and to find the CI run on `main` that covers the wave's merges, the latest `Refresh merged in PR` commit among them. The sub-epic's close reason lists refresh PRs, but not a bead PR a one-bead wave's `Refresh merged in PR` names.

## Comments on the epic

### `Retrospective`

```
Retrospective <sub-epic-id> (<date>)
Counts: …
…
Proposed: …
```

The whole form, line by line, is in `retrospective.md`, next to this file, under *Write it*; it isn't repeated here.

- **Written by** beads-ship when it closes a wave, as `retrospective.md` says: once per wave, 25 lines or fewer, from the wave's records alone. A number no record gives is `not recorded`.
- **Read by** beads-ship: an epic comment starting `Retrospective <sub-epic-id>` means that wave has one, so no other is written. A later retrospective reads the earlier ones' proposals to say whether they landed. The close report shows the `Counts:` and `Proposed:` lines.

## Comments an unattended run adds

Only in a repository whose config turns unattended runs on, and only while `/iwol:beads-run` runs a wave. They're listed here so a reader can tell them from the forms above; who writes each, and what it means, is in *Records* in `../beads-run/unattended.md`:

```
Unattended run <n> started <date>[, reviews: <options>]
Unattended run <n> finished: <result>
Unattended run <n> stopped: <reason>
Needs a person [run <n>]: <the question>
Left for a person <date> (run <n>)        then one line per step: Step <step> — <title>
CI re-run on PR #<k> at <head sha> (run <n>)
CI re-run on main, run <run-id> (run <n>)
Repair bead <bead-id> created (run <n>): <cause>
```

- **Written by** `/iwol:beads-run` (the three `Unattended run` forms, on the sub-epic) and by the three stage skills in their *Unattended mode*.
- **Read by** the skills' *Unattended mode* sections and `/iwol:beads-run`, straight from `bd comments <id> --json`. No script reads them: `wave-state.sh` and `coverage.py` print nothing for them, so a step left for a person still shows in `wave-state.sh`'s `retest` and `group-left` lines, and beads-ship's *Unattended mode* says how to read those. A `Left for a person` line counts only for a step of the latest plan with the same number and title (*Steps left for a person* in `../beads-run/unattended.md`), since a step's number means nothing outside its plan.
- **They change no other form.** An unattended run saves the same `Manual test plan`, with the same results, and writes the same `Finding`, `Re-tested` and `Ship session` comments as an attended one. How a step got its result goes in the plan's notes, which no skill parses.
- **On a `blocked` bead, none of them is written.** What would go on it, a `Needs a person` question or a `CI re-run on PR` record, goes on the sub-epic instead, naming the bead: a blocked bead's latest comment with none of this file's prefixes is taken for its blocked note.
- An attended run ignores them all: it reads the same state and asks the person the question itself.

## Not stored in bd

- **Replies on a PR** (`Fixed in <sha>:`, `Deferred to <bead-id>:`, `Not changing this:`) are in *Outcome replies* in `../ship/review-loop.md`, and when beads-ship posts each in its *Every thread gets a reply and a resolution*. `Deferred to <bead-id>:` is the GitHub reply; the bead's comment is `Deferred <finding id>: to <bead-id>, …`.
- **Branch and worktree names** come from ids and titles and are found by id (beads-implement's *Branch and worktree names*).
- **`/iwol:summarize-and-test`'s plan** is a PR comment that also starts `Manual test plan (<date>)`, with a line format of its own. It never goes to `bd`.
- **A blocked fix's changes** wait in a git stash named `<bead-id> blocked fix`.
