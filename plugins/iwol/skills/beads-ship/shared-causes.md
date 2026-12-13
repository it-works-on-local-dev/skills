# Shared causes

Read this when findings or triage items on several beads may share one cause (the same symptom on several beads, or a cause named in a file outside a bead's files, including a `Cause for` or `Needs outside this bead` comment), when fix mode reports a shared cause, when an item is sorted as a **Repair**, or when the owner chooses to fix a finding that needs another bead's file in both PRs (*A cause in another bead's file*, at the end).

Each bead's fix may change only its own files. When findings on several beads come from one cause in shared code (a UI kit component, a data-layer hook, a layout), a fix in each bead can only work around it: sizes estimated from the window, timers that wait out a race, copies of the shared hook. The symptom stays on every other screen that uses that code, and the workarounds have to come out again once the cause is fixed. Fix the cause once instead, in one repair bead, and never send findings that share a cause in shared code to each bead's own fix.

**Spot them before the fix round.** Group the open findings and triage items that may share a cause:

- the same symptom on several beads, such as a sheet that won't scroll or a value that flashes back as it saves;
- a cause a finding names in a file outside its bead's files, including a `Cause for <finding id>` comment that fix mode left on its bead (Step 1's `finding` line shows `cause`), or a `Needs outside this bead` comment its worker left during implementation (`needs-outside`).

For a group whose cause is in a file no bead owns (in no `Files:` comment of a bead whose PR hasn't merged, usually because it's already on `main`), offer the owner one repair bead up front, instead of sending the findings to each bead: the likely cause, the file, the findings it would replace, and its labels. Don't offer fixing each bead in its own files as the recommended choice; that's what produces the workarounds. If the file belongs to another bead, it's Triage's undeclared-dependency case instead.

Fix mode can find shared causes too. Its sub-agents leave those findings open and report the cause, with file:line evidence and the change the file needs. Fix mode records it on the bead as a `Cause for` comment and proposes a repair bead. Offer it to the owner in the same way.

On a yes:

1. Create the repair bead under the wave's sub-epic: `bd create --parent <sub-epic> --no-inherit-labels`, with `agent:`, `effort:` and `code-change` labels. Its description stands alone: the cause with file:line evidence, the change the shared file needs, every screen or bead it shows on (including ones already on `main`), and that the fix goes in the shared file with no per-screen workaround.
2. Add a `Finding` comment per cause. Its `Re-test:` lines cover the steps of every finding it replaces, each the step's full line as *`Finding`* in `state-formats.md` says, and its `Context:` names what it replaces: `moved here from <bead-id> (<finding id>), …` for findings, the thread or comment URL for triage items. It stands in for the `Deferred from` comment.
3. Add a `Files:` comment listing the shared files. Check that none of them is in the `Files:` comments of another bead whose PR hasn't merged. If the repair also needs a change in another bead's file, give that bead a finding for its own part and handle the pair as Triage's undeclared-dependency case.
4. Defer what it replaces. For a finding, add `Deferred <finding id>: to <repair bead-id>, shared cause in <file>` on its bead, and close the bead again if nothing else on it is open. For a triage thread, reply `Deferred to <repair bead-id>: …` on it and resolve it. A finding whose `Context:` is a thread, review or comment URL gets the same answer on that item (*Findings and their outcomes* in `SKILL.md`). Deferring doesn't make a failing check pass, so for a failing CI check, whether a triage item or a `CI, PR #<n>` finding, also add `Waits for <repair bead-id>: <check> fails on this cause` on the PR's bead. That PR waits for the repair bead's PR: once that merges, do **Sync with main** on it so its CI and review run again, and merge it once they pass.

The repair bead then goes through the **Fix round** and **Open the PRs** like any other bead. Its PR fixes the cause for every screen at once.

## A cause in another bead's file

A finding or triage item whose fix needs another bead's file is Triage's undeclared-dependency case, and the owner decides. To fix it in both PRs, give each bead a finding for its own part, each a whole `Finding` comment with its own `Re-test:` lines, and close the original with `Deferred <finding id>: split into <new finding ids>` so only the new findings stay open. The new finding on the original's bead keeps its `Context:`, so the thread or comment it came from is answered once that part lands. The other bead's finding gets `Context: split from <bead-id> (<finding id>)` instead, so nothing on its PR answers an item on the original's PR. If the original's bead has no part of its own, answer the item as a deferral to the other bead (*Findings and their outcomes* in `SKILL.md`).

If one PR needs the other's code, add `Waits for <bead-id>: needs <what>` on the dependent PR's bead, naming the other bead. That one merges first, and Step 1 item 6 then does **Sync with main** on the dependent PR so its CI and review run again with the prerequisite on `main`; merge it once they pass. Merging the first PR doesn't re-run the second one's checks.
