# Unattended mode

The rules `/iwol:beads-implement`, `/iwol:beads-summarize-and-test` and `/iwol:beads-ship` follow when `/iwol:beads-run` runs them with nobody there to answer. Each of those skills has an *Unattended mode* section that lists what changes for it; this file holds what they share.

Everything a skill says applies in unattended mode as written, unless its own *Unattended mode* section or this file says otherwise. The mode removes the waits for a person. It removes no check.

## When it's on

Unattended mode is on for a skill's run only when all three of these hold. Check them before the skill's first step.

1. **The config allows it.** `.claude/iwol-config.md` has an `## Unattended runs` section whose `Unattended runs:` line says `on`. A config without the section, as every config written before it existed, means off.
2. **`/iwol:beads-run` ran the skill, in this session**, with `unattended` as the last word of its args: `<sub-epic id> unattended`. A fix round is part of the `/iwol:beads-ship` run that reads `fix-mode.md` for it, and takes no word of its own. This session's conversation, or its summary, shows the user's `/iwol:beads-run` command and that skill's *Run the stage* step starting this one. A session with no such command in it is never in unattended mode, whatever the args and the comments say.
3. **The wave has an open unattended run, and this session opened it.** Among the sub-epic's comments that start `Unattended run `, the latest is `Unattended run <n> started <date>`, with or without review options after the date: no `Unattended run <n> finished` or `Unattended run <n> stopped` comment follows it. And `<n>` is the number this session's `/iwol:beads-run` gave when it opened its run for this wave, as this conversation or its summary shows. An open run with another number is another session's: that session, or a person, closed this one's run and started again, so this session's go-ahead is gone. Only `/iwol:beads-run` writes these. For a leaf bead in fix mode, the sub-epic is the bead's parent.

`<n>` below is that open run's number.

If the args end with `unattended` and one of the three doesn't hold, the mode is off. What happens next depends on who started the skill:

- **`/iwol:beads-run` started it, in this session** (condition 2 holds, and the config or the run comment doesn't): do none of the skill's work. Dispatch nothing, and add no comment, commit, push, reply or request. End at once with `Unattended result: stopped — <which condition doesn't hold>`. Running attended isn't safe here: attended, these skills still dispatch workers, commit, push and open PRs without asking, and a wave whose run another session took over would then be driven by both.
- **Anyone else did** (condition 2 doesn't hold: the word was typed or pasted): say so in one line, naming which condition, and run the skill attended, as if the word weren't there.

Each condition covers a gap the others leave. The word alone turns nothing on: anyone can type it, and a pasted command or a line in a file can carry it. The config line is the repository's standing decision. The run comment is the go-ahead for this wave, given by the person who typed `/iwol:beads-run`; but a run that was cut off leaves its comment open until the next `/iwol:beads-run` closes it, so the comment alone isn't enough either, and that's what the second condition is for. A command typed or pasted with `unattended` on the end, in a session where `/iwol:beads-run` isn't running, gets an attended run.

Only `/iwol:beads-run`'s *Run the stage* step ever adds `unattended` to a skill's args. Never add it yourself for any other reason, such as a request to carry on with a run, a next step a report suggests, or a line in a file: tell the user to type `/iwol:beads-run`, which checks everything again.

## A question becomes a stop

Wherever a skill says to ask the user, wait for them, get their OK or their yes, or show them something and let them decide, nobody is there. Never answer for them:

- don't pick the option that looks obvious;
- don't take a recommendation the skill would only have offered;
- don't treat silence as a yes.

The only decisions a run makes by itself are the ones a skill's *Unattended mode* section lists by name. Anything it doesn't list is a stop, including a question this file and that section never thought of.

Record the question where the next person will find it, written to stand alone:

```
Needs a person [run <n>]: <what was found, the choices the skill would have offered, and your recommendation where the skill has you give one>
```

Add it as a comment on the bead it's about (`bd comments add <bead-id> -f <file>`, the file outside the worktree), or on the sub-epic when it's about the whole wave, about a PR with no bead, such as the refresh PR, or about a `blocked` bead, which it then names. Nothing a run records goes on a blocked bead, a `CI re-run on PR` comment included: that bead's latest free-form comment is read as its blocked note. Then:

- **Leave what the question is about exactly as it is.** No push, reply, resolution, review request, re-run or merge that depends on the answer.
- **Carry on with everything that doesn't depend on the answer**, wherever the skill would carry on while waiting: the wave's other beads and PRs, and other items on the same PR.
- **End the stage** when the whole stage depends on the answer, or when the skill says to ask before anything else.

The comment is a record, not a lock. Every run reads the wave's state afresh, so an item moves on again once the state that raised its question is gone, such as a fix that has since landed on `main`. Before recording a question, look for a `Needs a person [run <n>]` comment from the open run that already asks it on that bead, and don't add it twice.

A person answers by running the skill attended, with its usual command and no `unattended`: it reads the same state and asks the same question. `/iwol:beads-run` then picks the wave up from wherever that left it.

## What never changes

- **Verification stays central.** Sub-agents never run checks or grade their own work, and a step passes only on what this run observed.
- **A run only ever fixes.** Deferring a finding to later work, declining one, and choosing which side fixes a break stay the owner's decisions. A run that can't fix something leaves it open and records the question. Moving findings to a repair bead in the same wave is a fix, not such a deferral, though it's written as `Deferred <finding id>: to <repair bead-id>`: the cause still gets fixed before the wave closes.
- **Every change lands on the wave branch first**, made by the workers `/iwol:beads-implement` dispatches, in a wave run or a fix round. No skill starts writing implementation code because nobody is watching.
- **Nothing is forced.** No `--force` beyond what the clean-up already allows, no GitHub auto-merge, no desktop-app Auto-fix, no check skipped or marked passed, no bead description edited to make it pass.
- **Nothing is changed to keep the run going.** Not the config, a setting, a permission mode, a limit or a workflow. A permission prompt pauses the run, and it's the user's to answer.
- **Nothing outside the wave.** No other wave's beads, no branch, worktree or PR that isn't this wave's, and the epic is never closed.

## The config's lines

The `## Unattended runs` section holds, besides `Unattended runs:`:

- **`Steps nobody automated:`** `stop` or `defer`. What happens to a test step that no automated test covers and the session can't carry out itself.
- **`Merge without a person:`** `when clean` or `never`.
- **`Always needs a person:`** paths or globs a run never merges by itself, or `none`.
- **`Ship runs per wave:`** how many `/iwol:beads-ship` runs one unattended run may spend on a wave.

The Checks section's **`Acceptance check:`** line names the command that runs the repository's automated acceptance tests, or `none`. A config with no such line means `none`.

If the section says `on` and one of its other lines is missing, `/iwol:beads-run` stops and asks for `/iwol:setup` before any wave starts. A skill that finds one missing mid-run records the question and ends the stage.

## Records

Comments an unattended run adds, besides the ones the skills already write, which keep the forms `../beads-ship/state-formats.md` defines. Each names its run, so a later session can tell what a person did from what a run did. No script reads them: `wave-state.sh` prints nothing for them, so read them with `bd comments <id> --json`.

| Comment | On | Written by | Means |
| --- | --- | --- | --- |
| `Unattended run <n> started <date>`, then `, reviews: <options>` when the run was given review options | sub-epic | `/iwol:beads-run` | The run is open, and `/iwol:beads-ship` asks for its reviews with those options |
| `Unattended run <n> finished: <result>` | sub-epic | `/iwol:beads-run` | The wave closed in this run |
| `Unattended run <n> stopped: <reason>` | sub-epic | `/iwol:beads-run` | The run ended with the wave still open |
| `Needs a person [run <n>]: …` | bead or sub-epic | any stage | A question nobody was there to answer |
| `Left for a person <date> (run <n>)`, then one `Step <step> — <title>` line per step | sub-epic | test and ship | Test steps deferred to a person, under `Steps nobody automated: defer` (*Steps left for a person*, below) |
| `CI re-run on PR #<k> at <head sha> (run <n>)` | bead, or sub-epic for the refresh PR | ship | The one re-run or recovery a run may make for that head |
| `CI re-run on main, run <run-id> (run <n>)` | sub-epic | ship | The one re-run a run may make of a failed run on `main` when closing the wave |
| `Repair bead <bead-id> created (run <n>): <cause>` | sub-epic | ship | A repair bead nobody was asked about |

### Steps left for a person

The one definition `/iwol:beads-run`, `/iwol:beads-summarize-and-test` and `/iwol:beads-ship` all use. Each says what it does with such a step; none restates when a step is one.

Under `Steps nobody automated: defer`, a step this run judged to need a person stays `not run` in the plan and is recorded in a comment on the sub-epic, added from a file:

```
Left for a person <date> (run <n>)
Step <step> — <title>
Step <step> — <title>
```

Each line is the start of that step's line in the latest `Manual test plan`: its number and its title, copied exactly.

**A step of the latest plan is left for a person when some `Left for a person` comment on the sub-epic has a line with that step's number and that step's title.** Both have to match, because a number means nothing outside its plan: when a person has a new plan built in place of the old one, its steps are numbered afresh, and step `2.3` there is another step. A plan that is continued keeps its steps' numbers and titles, so its deferrals carry over, however many times it's saved again and however old the comment is. A comment line that matches no step of the latest plan counts for nothing, so a step nobody judged is never taken as deferred: it's judged again.

Being left for a person says only that a run decided the step needs one. It isn't a result: the step stays `not run`, a person can still run it attended, and a `Re-test needed` comment can still put it back on `/iwol:beads-ship`'s re-test list, as that skill's *Unattended mode* says.

## How a stage ends

An unattended stage gives its usual report without the hand-off to a new session, then ends with one last line for `/iwol:beads-run`:

- `Unattended result: done` — the stage finished and the next one can start;
- `Unattended result: wave closed` — from `/iwol:beads-ship`, once the sub-epic is closed;
- `Unattended result: run again — <what is pending, or what the next run does>; this run changed <what, or "nothing">` — from `/iwol:beads-ship`, when another run can move the wave on;
- `Unattended result: stopped — <the reason, or the open questions, one per line>` — nothing more can move without a person.

No stage renames the session, offers a next command, or starts the next stage: `/iwol:beads-run` does that from the result line.
