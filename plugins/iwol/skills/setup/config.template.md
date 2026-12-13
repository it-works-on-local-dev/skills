# iwol config for this repository

<!--
Template for .claude/iwol-config.md. Every skill in the iwol plugin reads that file for everything
specific to a repository: the bead skills (beads-decompose-plan, beads-implement,
beads-summarize-and-test, beads-ship, beads-run), the PR and release skills, and, for its
Principles section, the planning skills (grill-me, digest-plan).

To adopt the plugin in a repository:
1. Enable it. The machine needs the iwol marketplace registered (see the README of
   it-works-on-local-dev/skills), and the plugin enabled, either through /plugin or by
   committing .claude/settings.json with {"enabledPlugins": {"iwol@iwol": true}}.
2. Start a new Claude Code session there and run /iwol:setup. It writes .claude/iwol-config.md
   from this template (migrating an old .claude/beads-config.md if there is one), enables the
   plugin in .claude/settings.json for everyone who clones the repository, writes the review
   workflow stub, and checks bd, gh, the worktree ignore rule and the review secrets.
   To fill it in by hand instead, save this template as .claude/iwol-config.md, replace every
   <placeholder>, and delete the sections or rows that don't apply.
-->

## Checks

The orchestrator runs these itself; sub-agents never do.

- **Full check:** `<command that type-checks, lints, formats and tests everything>`
- **<Other suite, e.g. database>:** `<command>` whenever `<what changed>`.
- **Finding every failure:** `<how to see all failures if the full check stops at the first one, or "n/a">`
- **Format:** `<command that rewrites files into the repository's format, or "none">`
- **Format check:** `<command that only checks the format and changes nothing, or "none">`
- **Post-wave refresh:** `<command to run once after a wave's changes are in and formatted, such as a knowledge-graph refresh, or "none">`
- **Acceptance check:** `<command that runs the automated acceptance tests, or "none">`, written as `<where the repository documents how to write one, e.g. AGENTS.md § Acceptance tests, or "not documented">`. Acceptance tests exercise behaviour from outside the code, the way a person testing by hand would: end-to-end, API or integration tests. With a command here, `/iwol:beads-decompose-plan` asks each bead for tests of its acceptance criteria, `/iwol:beads-implement` runs the command when it verifies a wave, and an unattended run uses the results in place of a person's test steps. A config without this line means `none`.

The format and refresh lines run once after changes land, in the order listed, before the checks.

## Generated files

Rebuilt by tooling, never copied between branches, and allowed to be touched by more than one bead in a wave. Delete the table if there are none.

**Ships** says which PR carries the file. `with each bead PR`: each bead's PR rebuilds and carries it. `once per wave`: bead PRs leave it out, and once every bead's PR has merged, one refresh PR cut from `main` rebuilds and ships it; for output nearly every bead changes, such as a knowledge graph the post-wave refresh rebuilds, so the bead PRs don't all conflict on it. In a wave with one bead PR, that PR rebuilds and carries the file itself, since there's nothing for it to conflict with, and the wave gets no refresh PR. A row with no Ships value ships with each bead PR.

| File | Rebuild when | Rebuild with | Restore the wave branch with | Ships |
| --- | --- | --- | --- | --- |
| `<lockfile>` | `<a manifest changed>` | `<install command>` | `<install command>` | `with each bead PR` |
| `<generated file>` | `<its inputs changed>` | `<command>` | `<command, or "nothing">` | `<with each bead PR or once per wave>` |

## Local services

- **<Service>:** `<how to start it>`, and anything to know before resetting or reconfiguring it.
- **Ports and URLs:** `<where they're documented>`

## Files to leave alone

Always untracked here. Never stage them: `<paths, or "none">`.

## Review

Describe the bot that reviews PRs, or write "Reviewer: none". With no reviewer, a PR is clean once its CI passes and every review thread from people is answered.

For the shared review workflow in it-works-on-local-dev/code-review, which runs each review with one of three engines, Claude, Codex or Antigravity, and which a repository calls from the stub `/iwol:setup` writes, write only the facts below. The workflow's own signals are in `ship/shared-review-workflow.md` in the iwol plugin, and the PR skills fill them in with these facts. For any other reviewer, leave the facts out and write the full form after them instead, with that reviewer's own signals under each label.

- **Reviewer:** the shared review workflow, called from `.github/workflows/<stub file, e.g. code-review.yml>`, posting as `<login>[bot]` (GraphQL login `<login>`). <Only where the stub's review job isn't named `Reviewer` (`Claude` on v1), or its workflow isn't named `Code Review`, add: "Its job is named `<job name>`, in the workflow `<workflow name>`.">
- **Review workflow ref:** `<v2, or v1 for a stub kept on v1; another ref the stub was kept at, followed by what it pins>`
- **Default reviewer:** `<claude, codex or antigravity>` <v2 only>
- **Claude defaults:** `<model>` at `<effort>` on `<sub or api>`, or `can't be used here` <on v1: `oauth` or `api-key`, or no credential where the ref doesn't offer the choice>
- **Codex defaults:** `<model>` at `<effort>` on `<sub or api>`, or `can't be used here` <v2 only>
- **Antigravity defaults:** `<model>` at `<effort>` on `<sub or api>`, or `can't be used here` <v2 only>
- **Secrets passed:** `<the engine secrets the stub passes, e.g. CLAUDE_CODE_OAUTH_TOKEN and OPENAI_API_KEY>`
- **Approve:** `<yes or no>`
- **Picker job:** `<no, or the picker job's name, e.g. Runner>`
- **Run names:** `<yes or no>` <only with a picker job>
- **Resolved findings count as clean:** `<yes or no>`
- **Review rules:** `<file, e.g. AGENTS.md, or "none">`, read from the base branch.

Write every line above, except these, which are left out: `Review workflow ref:` in the review workflow's own repository, whose stub calls it by its path; `Default reviewer:`, `Codex defaults:` and `Antigravity defaults:` on v1; and `Run names:` without a picker job.

**Full form, for any other reviewer.** Replace each value with that reviewer's own signals, keeping the labels:

- **Reviewer:** `<the bot's REST login, <app>[bot], and its GraphQL login>`, and the workflow or app it runs from.
- **When it reviews:** `<when it reviews by itself, and whether later pushes need a request>`. If a reviewer reviews every push by itself, or can't be asked, the skills never request reviews.
- **Requesting a review:** `<how to ask for a review, the options it takes, and what a request that fails to parse gets>`
- **In progress:** `<how a review in progress shows, and what ends a round>`
- **Clean:** `<what a clean review looks like, how it names the head it reviewed, and whether it comes with a formal GitHub approval>`
- **Findings:** `<how findings show: inline comments, a summary list, priorities>`
- **Counting review rounds:** `<what to count as one round>`
- **Resolved findings count as clean:** `<yes or no>`. Yes means a review on the head commit counts as clean once every thread from it has an outcome reply and is resolved, but never a review that requests changes or says it was partial. Say no if the reviewer always gives an explicit clean signal or approval.
- **Usage limit:** `<how a usage limit, a failed review and a withheld review show, and how to retry one>`
- **Review rules:** `<where its rules live, and the repository's own rules file, or "none">`

## CI

Write "CI: none" if no workflow runs on PRs.

- **Workflow:** `<workflow file in .github/workflows/, e.g. ci.yml>`, gating job `<job name, e.g. check>`. Name every job a PR's CI has to pass, e.g. jobs `check` and `database`.
- **Runs on:** `<hosted | self-hosted: <how to tell a queued job is waiting for one, and where recovering a stuck run is documented>>`. `hosted` means GitHub-hosted runners only, so a queued job is only waiting for GitHub. `self-hosted` means some gating job runs on the repository's own runners, so a job still `queued` once its run is `in_progress` can be waiting for one of them; the line then says how to tell and where recovering a stuck run is documented. A `runs-on` that reads a repository variable kept pointing at the repository's own runners while they're online is one example of how a repository ends up here, and a job that picks a runner and falls back to GitHub-hosted ones when none is online is another.
- **Recovering a stuck run:** `<where it's documented, e.g. docs/DEPLOYMENT.md § CI runners, or "none">`
- **Waiting for CI:** `/iwol:ship` waits for a pushed commit's run with its `scripts/wait-for-ci.sh` and the workflow file named above, for `<20 minutes, or longer if this repository's CI needs it>` (the script's `--minutes`).

## Git and GitHub

- **Base branch:** `<main>`. The skills use it wherever they say `main`.
- **Worktrees:** `.claude/worktrees/`, which must be listed in the tracked `.gitignore` so fresh clones ignore it too.
- **Worktree setup:** `<where preparing a new worktree (installing dependencies, copying env files, generating code) is documented, e.g. AGENTS.md § Worktrees, or "none">`. `/iwol:implement` and `/iwol:beads-implement` follow it in each worktree they create. Clean-up needs no pointer: `/iwol:ship` removes a merged PR's worktree itself.
- **Merge method:** `<merge | squash>`. Then, on the same line:
  - for `merge`, the merge commit's subject and body format: `<format>`;
  - for `squash`, either "GitHub deletes the branch on merge" or "the skill passes `--delete-branch`".
- **PR title format:** `<free | conventional commit>`. With `conventional commit`, keep `@word` out of PR titles: release-please links every `@word` in a title to that GitHub user's profile, which leaves a bogus link in the changelog.
- **Merge order:** `<any rule, e.g. database migrations in timestamp order, or "none">`
- **Auto-merge:** never. The skills merge PRs themselves and never enable GitHub's auto-merge.

## Unattended runs

Write "Unattended runs: off", or leave this section out, unless `/iwol:beads-run` should take waves from implementation to merged PRs with nobody answering. With it off, every skill works exactly as it does without this section, and `/iwol:beads-run` refuses to start.

- **Unattended runs:** `<on | off>`
- **Steps nobody automated:** `<stop | defer>`. What a run does with a test step that no automated test covers and the session can't carry out itself, such as one that needs a person's eyes or a real device. `stop`: the wave waits for a person to run those steps, before its PRs open or, for a step a fix brought back, before they merge. `defer`: the wave goes on, and the steps are listed on the sub-epic and in the run's report for a person to run later, such as at a demo.
- **Merge without a person:** `<when clean | never>`. `when clean`: a run merges a PR itself once the reviewer is clean on its head, its CI passed, every thread is answered and resolved, and no test step is failing or waiting for a re-test. Steps left for a person under `defer` don't hold a merge back, so with `defer` and `when clean` together, a PR can merge with steps nobody has run. `never`: a run takes each PR to that point and stops, and merging keeps needing a person's yes. `when clean` needs both a reviewer and CI: under "Reviewer: none" or "CI: none" a run never merges, whatever this line says.
- **Always needs a person:** `<paths or globs a run never merges by itself, e.g. infra/**, **/migrations/**, .github/workflows/**, or "none">`. A PR that changes a matching file is taken to ready and then waits for a person's yes.
- **Ship runs per wave:** `<a number, e.g. 8>`. How many `/iwol:beads-ship` runs one unattended run spends on a wave before it stops and reports. Each run watches CI and reviews for up to 30 minutes, so 8 is about four hours of waiting at most.

An unattended run only ever fixes. It never defers a finding to later work or declines one, never picks between two beads' files, and never goes past the fourth review round on a PR: each of those is recorded on the bead as `Needs a person` and waits. `/iwol:beads-run`'s `unattended.md` has the full rules.

## Releases

Write "Releases: none" if the repository has no release flow for the skills to drive. For release-please:

- **Release PR branch:** `<the Release PR's head branch, e.g. release-please--branches--main--components--<component>>`
- **Release workflow:** `<workflow file that creates the tag and the GitHub Release when the Release PR merges, e.g. release.yml>`
- **Deploy workflow:** `<workflow file the tag push runs, e.g. deploy.yml>`, gated by `<what has to pass before it deploys, e.g. lint, typecheck and unit tests in the same workflow>`. May be `none`, or the release workflow itself when the only deploy step is moving a tag (as a workflow that moves a `v<major>` tag to each release does). With no deploy workflow, `/iwol:create-release` watches only the release workflow's run.
- **Production version:** `<URL that reports the running build's version, e.g. https://example.app/api/version>`, answering `<the response's shape, e.g. {"version":"X.Y.Z"}, where builds other than production add "+<commit>">`. May be `none`, for a repository whose releases deploy nothing. With no production version, `/iwol:create-release` skips verification and reports the created tag and GitHub Release instead.
- **Migrations to check before a release:** `<directories whose new migrations a release must be inspected for, e.g. prisma/migrations and prisma-auth/migrations, or "none">`
- **Rollback:** `<where rolling back is documented, e.g. docs/DEPLOYMENT.md § Rollback>`

## Principles

Read at plan time by `/iwol:grill-me`, `/iwol:digest-plan` and `/iwol:beads-decompose-plan`. At most 20 lines. A line earns its place only if it is expensive to rediscover from the code and no hook, linter or CI check could enforce it; when one could, add the check instead. Past 20 lines, a new line replaces an old one. `/iwol:beads-ship`'s wave retrospective proposes lines to add and to retire.

- **Reader:** `<who reads the plans and digests, and what to explain for them, e.g. a front-end developer: define backend, data and infrastructure terms>`
- `<a rule every plan in this repository has to respect, e.g. "No new runtime dependency without the owner's yes". Delete this line if there are none yet.>`
