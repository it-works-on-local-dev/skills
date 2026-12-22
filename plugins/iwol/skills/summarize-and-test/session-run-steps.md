# Steps the session runs itself

How a manual test step gets its result when the session runs it instead of the user. Three places follow it: the *Unattended mode* sections of `/iwol:beads-summarize-and-test` and `/iwol:beads-ship`, and the offer `/iwol:beads-ship` makes in an attended re-test (`../beads-ship/session-run-re-test.md`). Each of them says which steps it runs this way, where a result is recorded, and what happens to a step that fails or needs a person.

Start the local services the steps need, as the config's Local services section says. Run the config's `Acceptance check:` once on the wave's code, when it names a command, and keep its per-test results. For each step, take the first of these that applies:

1. **Automated.** A test this run ran, in the acceptance check, performs the step's actions and asserts its expected result. Read the test to confirm that: one that only shares the feature's name, or asserts less than the step expects, doesn't count. Workers write the tests for their own beads, so a test is evidence only for what it demonstrably checks. The step's result is the test's.
2. **Run by this session.** No test covers it, but the session can perform the step's actions and observe its expected result first-hand, with an HTTP request, a command or a browser tool the session has. Do it, and record what you observed. A result inferred from reading the code isn't one.
3. **Needs a person.** The step needs a person's eyes or judgement, a real device, an account or a sign-in only they have, or anything else this session can't do or observe. Don't guess it, and never mark it passed.
