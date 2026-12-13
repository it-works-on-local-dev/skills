# A test session

What `/iwol:summarize-and-test` and `/iwol:beads-summarize-and-test` both do around the steps: the summary, running a split test one group per session, carrying it on, and the close. Each skill points at a section here and adds what is its own. How a step reads and runs is in `test-steps.md`, beside this file.

## The summary

- One line per unit: what changed, in plain terms. If a one-liner covers a unit, use one line; don't pad.
- One line on the mismatches the check against the code found, or a half-line saying there were none.
- Nothing else beyond the lines the skill adds, apart from a one-line transition into testing.

## One group per session

Don't run more than one group of a split test in a session unless the user asks. The next group starts in a new session, from a small context.

## Continuing a split test

When an earlier session's saved plan still has steps to run, carry on with it rather than planning again.

1. First find what the plan doesn't cover, the way the skill says. Plan steps for whatever of it has something to see, as a new group at the end, numbered as `test-steps.md` says, and save the plan again before going on. Keep the plan's groups and its existing steps' numbers: the plan's results, and anything else that names a step, refer to them.
2. Run the first group with steps still to run, which the skill defines, starting from the first of them. Before sending a step, do its recorded setup again, as the skill says.
3. Check the step against the current code: screens, labels and flows may have changed since the plan was saved, for example through fixes made after it. The plan keeps one line per step, so write each one out in full in the format `test-steps.md` gives.
4. Open with one line: the group this session runs, and what the earlier groups found.

## The close

When this session's testing is over, give a short close: how many of this session's steps passed, failed or were blocked, then the next step, as a lead-in line and one command in a `text` block, in the form the skill gives. While groups remain, the next step is the next group, which the lead-in names, in a new session. The skill says what else its close holds and which command comes after the last group.

Nothing more unless the user asks for detail.
