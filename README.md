# skills

The `iwol` plugin for [Claude Code](https://claude.com/claude-code), and the marketplace that serves it.

## What it is

- **The `iwol` plugin** (`plugins/iwol/`) gives Claude Code a way of working from plan to release:
  - the beads workflow, which turns a plan into work items and runs them through parallel sub-agents, manual testing and one pull request per item: `/iwol:beads-decompose-plan`, `/iwol:beads-implement`, `/iwol:beads-summarize-and-test` and `/iwol:beads-ship`;
  - `/iwol:beads-run`, which runs those three stages for a wave, or for every remaining wave of an epic, with nobody answering, in a repository whose config allows it (see [Unattended runs](#unattended-runs));
  - `/iwol:grill-me`, which stress-tests a plan or design before you build it, and `/iwol:digest-plan`, which boils the plan down to a one-minute go/no-go before you build it, as beads or as one PR;
  - the PR and release flows for everything else: `/iwol:implement`, `/iwol:ship`, `/iwol:summarize-and-test` and `/iwol:create-release`;
  - `/iwol:run-side-quest`, which does one task, a bead or a prompt, in a worktree of its own and leaves it committed on a local branch;
  - `/iwol:setup`, which adopts the plugin in a repository;
  - eight bead worker agents, the sub-agents `/iwol:beads-implement` hands each work item to;
  - an ADHD output style, which shapes every reply around the next action.
- **The `iwol` marketplace** (`.claude-plugin/marketplace.json`), which lists that one plugin, so Claude Code can install it straight from this repository.

The name `iwol` abbreviates it-works-on-local-dev, the organisation the plugin was written in. It stays `iwol` so that nothing that refers to it has to change: the command prefix `/iwol:`, the agent prefix `iwol:`, and the key `iwol@iwol` that turns the plugin on in a repository's settings.

The beads skills keep their work items in [Beads](https://github.com/steveyegge/beads), so they need its `bd` CLI. The PR and release flows use the GitHub CLI, `gh`. `/iwol:setup` reports either one when it's missing.

## Install

Register the marketplace on your computer:

```sh
claude plugin marketplace add it-works-on-local-dev/skills
```

The repository is public, so this needs no GitHub credentials.

Then turn on auto-update, so your computer receives new releases: in Claude Code, open `/plugin`, go to Marketplaces, select `iwol` and turn auto-update on. Registering the marketplace doesn't turn the plugin on anywhere; a repository does that when it adopts the plugin (next section).

### Developing the plugin

To work on the plugin itself, register the marketplace from a local clone of this repository instead of from GitHub:

```sh
claude plugin marketplace add <path to the clone>
```

The plugin then loads in place: an edit to a skill or agent in the clone is live in every project at its next session, with no copy, install or version bump. In a session that's already running, `/reload-plugins` picks it up.

## Adopt it in a repository

1. In the repository, run:

   ```sh
   claude plugin install iwol@iwol --scope project
   ```

   This writes `.claude/settings.json`, which turns the plugin on for everyone who clones the repository and has the marketplace registered. Commit it. Keep `--scope project`: without it, the plugin is turned on in every project on your computer instead. Never add `extraKnownMarketplaces` to that file: the marketplace's source differs from computer to computer (GitHub on most, a local clone for someone developing the plugin).

2. In Claude Code, in the repository, run `/iwol:setup`. It:
   - asks which reviewer the repository's pull requests use: the public review workflow, which reviews with Claude, Codex, Antigravity (experimental) or a mix (see [The review workflow](#the-review-workflow)), another review bot, or none;
   - writes `.claude/iwol-config.md`, the file every iwol skill reads for the repository's checks, reviewer, CI, merge method, releases and planning principles;
   - writes the review workflow stub, when you chose the public review workflow;
   - asks whether `/iwol:beads-run` may run waves unattended here, which is off unless you say yes (see [Unattended runs](#unattended-runs));
   - offers to clean up what `bd init` writes besides the database: its agent instructions in `AGENTS.md`, `CLAUDE.md` and `.claude/settings.json`, which clash with the iwol skills, become one short Beads section in `AGENTS.md`, its Codex and Cursor files are removed, and its git hooks in `.beads/hooks/` are removed and the `core.hooksPath` that points at them unset, a setting every worktree shares;
   - offers to pin Dolt auto-push off in `.beads/config.yaml` (`dolt.auto-push: false`), so a future `bd` default can't start pushing the issue database after writes;
   - reports what's still missing, such as `bd`, `gh`, `python3`, the ignore rule for `.claude/worktrees/`, and the review workflow's secrets;
   - lists local copies of the plugin's skills and agents that the repository should delete, since the plugin now provides them.

   Run it again whenever the repository's checks, CI or reviewer change, to re-check the setup.

A repository that has adopted the plugin holds only a settings file and a config file, plus a workflow stub when it uses the public review workflow. Everything else comes from the plugin.

## What the plugin ships

Naming rule:

- A skill folder `plugins/iwol/skills/<name>/` is the command `/iwol:<name>`.
- An agent file `plugins/iwol/agents/<name>.md` is the agent `iwol:<name>`.

### Skills

A skill that hands off to another ends with the next command to run, in a block the Claude desktop app gives a Copy button, so the next session starts from a paste.

Model and Effort are the settings recommended for the session that runs the skill. Each is a floor: a stronger model or a higher effort is always fine. Set them with `/model` and `/effort` in the CLI, or with the model and effort pickers in the Claude desktop app. `/iwol:beads-decompose-plan` sets its own effort, `xhigh`, for the turn you run it in, which given a plan path is usually the whole decomposition; that turn runs at `xhigh` even in a `max` session. If it stops to ask you something and your session is below `xhigh`, set `/effort xhigh` before you answer. `/iwol:beads-implement`'s row is for the session that orchestrates the wave; its workers take their model and effort from each bead's labels (see [Agents](#agents)).

| Command | What it does | Model | Effort |
| --- | --- | --- | --- |
| `/iwol:beads-decompose-plan` | Turns an implementation plan, spec or design doc into a graph of beads: one epic, sub-epics as strictly sequential waves whose beads all run in parallel, and each bead labelled with agent fit, effort and task kind. Before it creates anything, a bundled script checks that the beads cover every numbered acceptance criterion of the plan and that no two beads in a wave touch the same file. | `fable`, else `opus` | `xhigh` |
| `/iwol:beads-implement` | Runs a wave: fans its beads out to parallel worker agents, then verifies all the results centrally. Also runs fix rounds on beads with open findings, usually for `/iwol:beads-ship`. | `opus` | `high` |
| `/iwol:beads-summarize-and-test` | Summarises a wave, checks it against the code and against the plan's acceptance criteria, and walks you through manual testing one step at a time, splitting a long test into groups run one per session. Failures are recorded on the beads for `/iwol:beads-ship`. | `opus` | `high` |
| `/iwol:beads-ship` | Takes a tested wave to merged pull requests, one per bead: splits the wave branch into bead branches, opens the PRs, triages review comments and CI failures, sends fixes through `/iwol:beads-implement`, offers to run the re-test steps that already passed and haven't changed itself, resolves every thread, merges, and closes the wave with a short retrospective, written on the epic, of what the wave cost and what would have stopped its findings earlier. It watches the wave's CI and reviews for up to 30 minutes, then offers the next run in the same session or a new one. | `fable`, else `opus` | `xhigh` |
| `/iwol:beads-run` | Runs `/iwol:beads-implement`, `/iwol:beads-summarize-and-test` and `/iwol:beads-ship` in turn for a wave, or for every remaining wave of an epic, in unattended mode: the session runs the test steps itself, a PR that meets the config's conditions merges without a yes, and anything only a person can decide is recorded on the bead and stops the wave. Only where the config turns unattended runs on. You run it yourself; Claude doesn't start it on its own. Its row is for the session that runs every stage. | `fable`, else `opus` | `xhigh` |
| `/iwol:grill-me` | Interviews you relentlessly about a plan or design until every branch of the decision tree is resolved, then writes the plan to `plans/<slug>.md`, uncommitted, with numbered acceptance criteria, for `/iwol:digest-plan` to read. | `fable`, else `opus` | `xhigh` |
| `/iwol:digest-plan` | Compresses a plan, usually the one `/iwol:grill-me` just produced, into a digest you can read in under a minute: outcome, blast radius, decisions locked in, risks, proof it works, and a one-line verdict. The go/no-go before building: an approved digest ends with the next command, `/iwol:beads-decompose-plan` or `/iwol:implement` with the plan file's path, as the plan's route says. | `opus` | `high` |
| `/iwol:implement` | Starts work that isn't a wave in its own named worktree, `.claude/worktrees/<prefix>-<description>` on the branch `<prefix>/<description>`, moves the session into it, then does the work there and stops at checked, uncommitted changes. Given a plan file, such as the one `/iwol:grill-me` writes, it names the branch from the plan's title and builds what the file says. Given the name of a worktree that exists, it moves the session back in and waits. Its row covers the work too, since the session does it inside the skill, so set what the work needs. | `opus` | `high` |
| `/iwol:run-side-quest` | Does one task, a bead or a free-form prompt, in its own worktree off the base branch, runs the full check, and commits it to a local branch it never pushes. Then removes the worktree, keeps the branch, and tells you how to pick it up. You run it yourself; Claude doesn't start it on its own. Its row covers the task too, since the session does the work inside the skill, so set what the task needs. | `opus` | `high` |
| `/iwol:ship` | Commits the session's changes and opens a PR against the base branch (draft by default), or pushes follow-up commits to the branch's open PR. Waits for CI, runs the Claude review loop, marks drafts ready, and merges and cleans up the branch the way the repository's config says. | `opus` | `high` |
| `/iwol:summarize-and-test` | The same as `/iwol:beads-summarize-and-test` for changes that aren't a wave: summarises a branch or PR, checks it against the code, walks you through manual testing step by step, then fixes what failed and re-tests it. | `opus` | `high` |
| `/iwol:create-release` | Cuts a production release by merging the Release PR that release-please keeps open, on your explicit go-ahead, after showing its version and changelog and checking new database migrations for destructive statements. Then watches the tag and the GitHub Release, watches the tag's deploy run when the config names a deploy workflow, and verifies production when the config names a version URL. For repositories whose config describes releases. | `opus` | `high` |
| `/iwol:setup` | Sets up the plugin in a repository, or re-checks one that already uses it: writes `.claude/iwol-config.md`, enables the plugin in `.claude/settings.json`, writes the review workflow stub when the repository uses the public review workflow, offers to clean up the agent instructions, git hooks and `core.hooksPath`, and Codex and Cursor files `bd init` writes, offers to pin Dolt auto-push off in `.beads/config.yaml`, and reports what's missing and which local skill or agent copies to delete. | `sonnet` | `high` |

**Choosing the reviewer.** `/iwol:ship`, `/iwol:beads-ship` and `/iwol:beads-run` take an optional reviewer, in the words a `/review` line takes: `[claude|codex|antigravity] [model] [effort] [sub|api]`. For example, `/iwol:ship antigravity`, `/iwol:beads-ship <sub-epic id> codex high` or `/iwol:beads-run <id> antigravity`. It applies to every review of that session's PRs, that ship run or that unattended run, and changes nothing in the config. Without it, reviews use the review workflow's default reviewer. Name only an engine the repository's review stub passes a secret for.

### Session names

In the Claude desktop app, the bead skills name their session after the bead they run on, so the sidebar shows what each session is doing. `/iwol:implement` and `/iwol:run-side-quest` leave the session's title alone, so that session keeps the name the app gave it. A CLI session can't be renamed, so it keeps its name.

| Skill | Session name |
| --- | --- |
| `/iwol:beads-decompose-plan` | `[<epic id>] decompose` |
| `/iwol:beads-implement` | `[<id>] implement`, for the sub-epic or leaf bead it was given; a fix round runs inside a `/iwol:beads-ship` session and keeps that session's name |
| `/iwol:beads-summarize-and-test` | `[<id>] summarize and test`, or `[<id>] summarize and test-<group>` for one group of a split test |
| `/iwol:beads-ship` | `[<sub-epic id>] ship-<n>` for the wave's nth run, counted by the `Ship session <n>` comments each run adds to the sub-epic; a session that runs it again, by the command, by asking for it in words or by `here`, takes the new run's number |
| `/iwol:beads-run` | `[<id>] run`, for the epic or sub-epic it was given; the stages it runs keep that name |

### Worktrees

The Claude desktop app gives each session a worktree with a random name before the session starts. The skills give every piece of work a worktree named after it instead, all under `.claude/worktrees/`, which the repository git-ignores:

| Work | Branch | Worktree | Made by |
| --- | --- | --- | --- |
| A Beads wave | `feature/<sub-epic id>-<title>` | `<sub-epic id>-<title>` | `/iwol:beads-implement` |
| Anything else | `<prefix>/<description>`, with one of `/iwol:ship`'s branch prefixes (`feat`, `fix`, `hotfix`, `docs`, `refactor`, `test` or `chore`) | `<prefix>-<description>` | `/iwol:implement` |
| A side quest | `<prefix>/<description>` as above, where a bead's `<description>` is `<bead id> <title>` put through the description rule as one string | `<prefix>-<description>` | `/iwol:run-side-quest` |

Start the session for new work in the main checkout (in the desktop app, with the session's worktree option off), then run `/iwol:implement <description>` or `/iwol:beads-implement <sub-epic id>` (or `/iwol:beads-run <id>`, which runs the latter). The skill creates the worktree from the base branch and moves the session into it, so its commands, edits and sub-agents all run there, and the desktop app's diff and file panes follow. The main checkout's branch and files are never touched.

A later session gets back in with `/iwol:implement <prefix>/<description>`. `/iwol:beads-implement`, `/iwol:beads-summarize-and-test`, `/iwol:beads-ship`, and `/iwol:summarize-and-test` given a PR, move into the worktree that holds their branch by themselves; `/iwol:summarize-and-test` with no PR tests the folder the session is in. Once the work has merged, `/iwol:ship` or `/iwol:beads-ship` checks that nothing would be lost, brings the session back to where it started, and removes the worktree. `/iwol:run-side-quest` removes its worktree as soon as the work is committed, and keeps the branch. No skill renames or moves the desktop app's own worktrees, and none removes one mid-session.

The shared rules are in [`plugins/iwol/skills/implement/worktrees.md`](plugins/iwol/skills/implement/worktrees.md).

### Agents

Eight bead workers, `iwol:bead-<model>-<effort>`, for model `opus` or `sonnet` and effort `low`, `medium`, `high` or `xhigh`. `/iwol:beads-implement` dispatches each bead to the worker that matches its `agent:` and `effort:` labels. They're meant only for that: each takes a single bead's text and reports back what it changed. Dispatch goes through the `Agent` tool only; the `Workflow` mode the skill once offered on request is gone, since the worker definitions carry the effort it existed to set, and everything after dispatch is judgement the orchestrating session does as results land (the skill's *How a bead is dispatched* says more). The eight files are generated: edit `plugins/iwol/agent-template/bead-worker.md`, then run `plugins/iwol/agent-template/generate.sh`.

### Output styles

An output style file `plugins/iwol/output-styles/<file>.md` is the style `iwol:<name>`, where `<name>` is the `name` in its frontmatter. An output style shapes every reply in a session, and the plugin turns none on by itself.

- **`iwol:adhd`** shapes replies for a reader with ADHD: it leads with the next action, numbers multi-step work, restates where things stand every turn, holds tangents back, gives concrete time estimates, and makes finished work visible. It keeps Claude Code's coding instructions. Saying "stop adhd mode" or "normal mode" in the conversation pauses it, and "adhd mode" resumes it.

To select it, run `/output-style iwol:adhd`, or pick it under **Output style** in `/config`. Both save it to `.claude/settings.local.json`. To set it without the menu, for example in the desktop app, or for every project in `~/.claude/settings.json`, add `"outputStyle": "iwol:adhd"` to a settings file; that value is case-sensitive. The new style applies from your next message. `/output-style default` switches back.

## Unattended runs

By default every wave is attended: `/iwol:beads-summarize-and-test` walks you through the test steps, and `/iwol:beads-ship` asks before it acts on a triage and before it merges. `/iwol:beads-run <epic id or sub-epic id>` runs the same three skills with nobody answering. It's off until a repository's config turns it on, and without it nothing about the other skills changes. To pick the reviewer for a run, add it after the ID: `/iwol:beads-run <id> antigravity`.

**Turning it on.** Run `/iwol:setup` and say yes when it asks about unattended runs. It writes an `## Unattended runs` section to `.claude/iwol-config.md`:

| Line | What it decides |
| --- | --- |
| `Unattended runs:` | `on` or `off`. A config without the section means off. |
| `Steps nobody automated:` | `stop` or `defer`: whether a wave waits for a person to run the test steps the session can't run itself, or goes on and lists them. |
| `Merge without a person:` | `when clean` or `never`: whether a run merges a clean PR itself, or takes each PR to ready and stops. |
| `Always needs a person:` | Paths a run never merges by itself, such as migrations or infrastructure. |
| `Ship runs per wave:` | How many `/iwol:beads-ship` runs a wave gets before the run stops and reports. |

The Checks section's `Acceptance check:` line names the command that runs the repository's automated acceptance tests. With one set, `/iwol:beads-decompose-plan` asks each bead for tests of its acceptance criteria, and `/iwol:beads-implement` runs them with the other checks, in attended waves too.

**What a run does differently.** Unattended mode is on for a stage only when the config says `on`, `/iwol:beads-run` ran the stage with `unattended` in its args, and the wave's sub-epic has an open `Unattended run <n> started` comment, which only `/iwol:beads-run` writes. Typing `unattended` after a command by hand, in a session where `/iwol:beads-run` isn't running, gets an attended run.

- **Testing.** The session builds the same test plan, then gives each step a result itself: from an automated test that asserts what the step expects, or by performing the step and observing the result. A step that needs a person's eyes is never marked passed: the wave stops for it, or lists it, as the config says.
- **Triage.** A run goes ahead with fixes, repair beads for shared causes, and one re-run of a flaky check. It never defers a finding to later work or declines one, never answers a repeated one by itself, and stops a PR's loop at the fourth review round.
- **Merging.** A PR merges without a yes only when it's ready by `/iwol:beads-ship`'s usual conditions, the config says `when clean`, the repository has both a reviewer and CI, and the PR touches none of the paths that always need a person. GitHub's auto-merge stays off.
- **Questions.** Everything else the skills would ask is recorded on the bead as `Needs a person [run <n>]: …` and left exactly as it is. The run carries on with the rest of the wave, and stops once nothing more can move.

**When it stops.** The report lists what merged, what is ready and waiting, and each open question. Answer them by running the stage attended, with its usual command, then run `/iwol:beads-run` again: it picks the wave up from its state in git, GitHub and `bd`.

A run needs a session that can work without permission prompts, and a machine or environment that stays up for it; setting those up is outside the plugin. The shared rules are in [`plugins/iwol/skills/beads-run/unattended.md`](plugins/iwol/skills/beads-run/unattended.md).

## Releases and versions

The plugin is released with [release-please](https://github.com/googleapis/release-please). Pull request titles follow [Conventional Commits](https://www.conventionalcommits.org/), and release-please keeps a Release PR open that collects them. Merging the Release PR:

- tags the release `vX.Y.Z`;
- writes the release notes to [`CHANGELOG.md`](CHANGELOG.md);
- bumps `version` in `plugins/iwol/.claude-plugin/plugin.json`.

Claude Code updates an installed plugin when that version changes, and the marketplace entry carries no version of its own, so a computer that registered the marketplace from GitHub receives releases, not every merge to `main`. A computer that registered it from a local clone loads whatever the clone has checked out.

To stay on one release, add the tag to the marketplace source when you register it, for example `claude plugin marketplace add it-works-on-local-dev/skills#<tag>` with a tag such as v1.2.0.

Versions follow semver, and the major number is a signal: a major release, from a PR whose title carries a `!` (such as `feat!: …`), breaks something you rely on. Usually the repository's config changes shape, and running `/iwol:setup` again migrates it; a section below says what else to do for a release that breaks something else. 2.1.0 is the one minor release that removes commands: it finishes the renaming 2.0.0 started.

### Upgrading to 2.0.0

2.0.0 renames five skills so every command starts with a verb. The old commands stop existing once the plugin updates; there are no aliases.

| Old command | New command |
| --- | --- |
| `/iwol:beads-pr` | `/iwol:beads-ship` |
| `/iwol:beads-summary-and-test` | `/iwol:beads-summarize-and-test` |
| `/iwol:plan-digest` | `/iwol:digest-plan` |
| `/iwol:summary-and-test` | `/iwol:summarize-and-test` |
| `/iwol:side-quest` | `/iwol:run-side-quest` |

The labels follow: `/iwol:beads-summarize-and-test` names its session `[<id>] summarize and test` (was `summary and test`), and `/iwol:beads-ship` names its session `[<sub-epic id>] ship-<n>` (was `pr-<n>`) and counts its runs by `Ship session <n>` comments on the sub-epic (was `PR session <n>`).

**Close every open wave before your computer gets 2.0.0.** `/iwol:beads-ship` doesn't count the `PR session <n>` comments a wave in flight already has. Updates arrive per computer, not per repository: with auto-update on, 2.0.0 reaches every repository on the computer as soon as the Release PR merges. To finish a wave first, turn auto-update off for the `iwol` marketplace, or register the marketplace at `#v1.8.0` (see above). Once the waves are closed, undo it: turn auto-update back on, or register the marketplace again without the tag and turn auto-update on.

`/iwol:setup` reports local copies in `.claude/skills/` under the old names as replaced, for you to delete.

### Upgrading to 2.1.0

2.1.0 renames the two skills for work that isn't a wave, so each mirrors its Beads counterpart: `/iwol:implement` beside `/iwol:beads-implement`, and `/iwol:ship` beside `/iwol:beads-ship`.

| Old command | New command |
| --- | --- |
| `/iwol:start` | `/iwol:implement` |
| `/iwol:create-pr` | `/iwol:ship` |

The old commands stop existing once the plugin updates; there are no aliases. It's a breaking rename released as a minor, because it finishes what 2.0.0 started. Nothing in flight needs closing first: branch and worktree names don't change, so `/iwol:implement <prefix>/<description>` and `/iwol:ship` pick up work that `/iwol:start` began.

A bare `/ship` is Claude Code's own command, not this plugin's: it opens a PR without the repository's iwol config. Type `/iwol:ship`.

`/iwol:setup` reports a local `create-pr` copy in `.claude/skills/` as replaced, for you to delete.

## The review workflow

The plugin's PR skills read the reviews on a pull request and act on them. They work with any of three set-ups, which `/iwol:setup` asks about:

- the public review workflow in [`it-works-on-local-dev/code-review`](https://github.com/it-works-on-local-dev/code-review), with Claude, Codex or Antigravity (experimental), or a mix of them, as the engine;
- another review bot;
- no reviewer.

The workflow's own README and the pages under its `docs/` cover calling it, creating the GitHub App it posts as, the Codex and Antigravity credentials, and its versioning. You don't need to write the calling workflow yourself: `/iwol:setup` writes the stub for you when you choose this reviewer, as `.github/workflows/code-review.yml` calling `code-review.yml@v2`, the tag that moves to each compatible 2.x release. A repository whose stub still calls `claude-code-review.yml@v1`, frozen at 1.2.1 with Claude as its only engine, keeps working: the PR skills read both versions' signals, and `/iwol:setup` offers to move the stub to v2 when it re-checks the repository.

## Checks this repository runs on itself

CI runs, on every pull request and on every push to `main`:

- `actionlint` on the repository's workflows;
- `claude plugin validate .`, for the marketplace;
- `claude plugin validate plugins/iwol`, for the plugin.

## License

[MIT](LICENSE).
