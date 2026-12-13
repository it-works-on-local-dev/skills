# Wave retrospective

Read this from *Stage — Close the wave* (in `close-and-cleanup.md`), step 4, once per wave. No other stage needs it.

The workflow's rules have only ever grown: each incident added one, and nothing measured whether a rule paid for itself. The retrospective is where a wave's own records say what the wave cost and what would have stopped its findings earlier, and the one place a rule can be retired as well as added. It proposes and never applies: no edits, no new beads, no question to the user. The owner picks up a proposal through `/iwol:implement` if they want it.

## Once per wave

If the epic already has a comment starting `Retrospective <sub-epic-id>`, an earlier run wrote it. Don't write another.

## Use the records, not memory

Most of the wave happened in other sessions, so take everything from what it recorded:

- **On the sub-epic:** the `Ship session <n>` comments, the latest `Manual test plan`, and the `Re-test needed` and `Re-tested` comments.
- **On each bead:** its `Finding [<source>]` comments and their outcomes (`Resolved`, `Deferred`, `Declined`), plus `Cause for`, `Needs outside this bead`, `Waits for` and `Review retried` comments, and any comment left when it was blocked.
- **On each PR:** its review rounds, counted the way the `Counting review rounds:` signal says (*Where the signals come from* in `../ship/review-loop.md`).

Every line you write cites the bead and finding id, or the PR, it came from. A number no record gives is `not recorded`, never an estimate.

## What to work out

1. **Counts.** Beads, with how many were repair beads added after the decomposition; PRs; findings by source; findings deferred and declined; re-tests; ship sessions; review rounds per PR.
2. **Causes.** Group the findings by what caused them, not one line per finding: five findings from one missing shared component are one cause. A wave with no findings has none, and says so.
3. **Two answers per cause.**
   - **This time:** what was done about it, from the outcome comments.
   - **Next time:** the cheapest thing that would have stopped it before it became a finding, and where that belongs. Try these in order, and stop at the first that fits:
     1. `Check:` something a machine runs, such as a test, a lint rule, a CI job or a hook.
     2. `Plan:` a criterion that was missing or too vague to test.
     3. `Decomposition:` a bead that was too large, a shared capability that should have been its own earlier bead, a criterion no bead covered.
     4. `Principle:` a line for the config's *Principles* section, only if it passes that section's test: expensive to rediscover, and nothing a machine could check.
     5. `Skill:` a change to a skill's text, for the plugin's maintainer.
     6. `nothing`: a one-off. Say so; don't invent a rule for it.

   Most causes should end in `nothing` or `Check:`. A new prose rule is the most expensive answer, because every later session reads it.
4. **Earlier proposals.** Read the epic's earlier `Retrospective` comments. For each thing they proposed, say whether it landed, with the evidence (a commit, a file and line, a config line), `not landed`, or `no evidence found`, which is not the same as not done. Don't propose again what an earlier retrospective proposed, unless this wave adds new evidence; then say so.
5. **Something to retire.** If this wave shows a rule isn't earning its place, such as a *Principles* line that a new check now enforces, propose retiring it. A `Principle:` proposal that would take the section past its cap names the line it replaces.

## Write it

Add one comment to the epic (`bd comments add <epic-id> -f <file>`, the file outside the worktree, such as one `mktemp` makes), in this form and in 25 lines or fewer:

```
Retrospective <sub-epic-id> (<date>)
Counts: <b> beads (<r> repair) · <p> PRs · findings: <m> manual test, <c> codebase check, <v> review, <i> CI · <d> deferred, <x> declined · <t> re-tests · <s> ship sessions · review rounds: #<n> <k>, #<n> <k>
Earlier proposals: <proposal> — landed (<evidence>) | not landed | no evidence found. Or "none".
1. <cause, in one line> [<bead-id> <finding id>, …]
   This time: <what was done>
   Next time: <Check | Plan | Decomposition | Principle | Skill>: <the change, in one line>. Or "nothing, one-off".
Proposed: <the changes worth making, most valuable first, one per line, each starting Check:, Plan:, Decomposition:, Principle:, Skill: or Retire:>. Or "none".
```

Give the close report the `Counts:` line and the `Proposed:` lines, and nothing else from it.
