# Offering to run re-test steps

*Stage — Re-test* reads this in an attended run, before it sends any step, when the re-test list has a step whose current result is a pass. The user already passed those steps once, and they're back only because a fix touched a bead they cover. So the session offers to run the ones that haven't changed, and the user tests the rest.

## 1. Find the steps that qualify

A step qualifies only when all of these hold:

- **It passed before:** its current result, on its `retest` line, is a pass. A step that failed last time stays with the user, who saw the failure and says whether it's gone. So does one that was never run, since nobody has seen it pass.
- **It's unchanged:** checked against the code as it now is (the stage's step 4), its actions and expected results are still the ones its line in the plan gives. A renamed button or a changed message is a change.
- **You can redo its setup:** what its line records, and anything it relies on from earlier steps.
- **You can run it:** `../summarize-and-test/session-run-steps.md` sorts it as automated or run by this session, not as needing a person. Sort the steps now, running the config's `Acceptance check:` first when it names a command, but don't perform any step yet.

What kind of fix brought the step back makes no difference.

If no step qualifies, go on with the stage as it's written, and don't mention the offer.

## 2. Make the offer

Ask one question, before sending any step. Name each step that qualifies by its number and title, and say how many steps stay with the user. For a step a test covers, name the test, and say so if it failed just now. For example:

> 3 of the 5 re-test steps passed before and haven't changed since. I can run them myself:
>
> - Step 1.2 — Add an item to the cart
> - Step 1.4 — Change an item's quantity
> - Step 2.1 — Remove an item (covered by the test `removes an item`)
>
> The other 2 are yours either way. Shall I run these 3, or only some of them?

A question card is fine here, since no step is open. The user can accept all of them, some or none. Every step they don't accept is theirs. On a no, go on with the stage as it's written.

Make the offer on every run that has a step that qualifies, whatever the user answered on an earlier run.

## 3. Run the accepted steps

Run them all before sending the user's first step, across every group: the split into groups protects a person from a long sitting. A failure found now can also mean a fix round that touches the user's steps.

Do each step's setup, then give it its result as `../summarize-and-test/session-run-steps.md` says. Tell the user one line per step: its number and title, its result, and either the test that covers it or what you saw.

Two kinds of step go to the user instead:

- **A step that fails,** by a failing test or by what you saw. Add no `Finding` and reopen no bead: a session driving a browser can fail a step for reasons that aren't bugs, and a false failure costs a fix round. Nothing saved says it failed, so a later run would only see the old pass and offer the step again. So send it in this run, whatever its group, and before the user's other steps. Redo its setup, since your run may have changed it, and send it in full like any other. The user's reply decides its result, even when it goes against what you saw: a pass is a pass, so record it and move on. You can say in one line that you saw something else, but don't question the reply or send the step again. Its line on why it's back is one of:
  - `Passed before; I ran it after the fix for <the one-line summary of the finding whose fix touched it> and saw: <what you saw>.`
  - `Passed before; after the fix for <the one-line summary of the finding whose fix touched it>, the test <test name> failed: <its message>.`
- **A step that turns out to need a person.** Say so, and why, in its line. It keeps the stage's own line on why it's back.

## 4. Send the user's steps

Send them as the stage says, one at a time, starting with any that failed for you. When the steps are split into groups, those go in this run's group. Count only the user's steps, in each step's place in the run and in the split into groups of about 10. If none are left, go straight to recording.

## 5. Record the results

The run still adds one `Re-tested` comment, and its first line names every step that passed, whoever ran it. Below that line, add one line for each step whose pass came from your own run, in the form *`Re-tested`* in `state-formats.md` gives. A step that failed for you and then passed for the user is the user's pass, and gets no line.

If the user stops early, still record the passes so far, yours included. If a step that failed for you is still unanswered, name it in the run's closing message, with what you saw.
