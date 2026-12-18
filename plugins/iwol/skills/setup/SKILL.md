---
name: setup
description: Set up the iwol plugin in a repository, or re-check a repository that already uses it. Writes .claude/iwol-config.md, the file every iwol skill reads for the repository's checks, reviewer, CI, merge method and releases, migrating an old .claude/beads-config.md; enables the plugin in .claude/settings.json; asks which reviewer the repository uses and, for the public review workflow (Claude, Codex, Antigravity or a mix), writes its stub; offers to clean up the agent instructions, git hooks and Codex and Cursor files bd init writes; and reports what's still missing, such as bd, gh, the worktree ignore rule, the review secrets, and local skill or agent copies to delete. Use when adopting the plugin in a repository, when another iwol skill stops because .claude/iwol-config.md is missing, when the user runs /iwol:setup or says things like "set up iwol", "set up the plugin in this repo", "configure beads for this repo" or "create the iwol config", and to re-check the setup after the repository's tooling changes.
---

# Setup

Set up a repository to use the iwol plugin, or re-check one that already does. This is the single entry point for adopting the plugin. It writes up to three files, `.claude/iwol-config.md`, `.claude/settings.json` and the review stub `.github/workflows/code-review.yml` (`claude-code-review.yml` in a repository kept on v1 of the review workflow), and checks everything else the other iwol skills rely on. It also cleans up the agent instructions, git hooks and Codex and Cursor files that `bd init` writes, which clash with the iwol skills or with how the repositories use Beads, and pins Dolt auto-push off in `.beads/config.yaml`. It doesn't decompose plans, create beads, open PRs or run anything.

Three rules:
- **Work it out, don't guess.** Every value comes from a file in the repository, a command's output, or the user. When something can't be determined, ask.
- **Nothing is saved without the user's yes, and a re-check shows only the differences.** Show each file before saving it. If it already exists, show only what would change, and propose a change only where a value differs in substance, never to reword one that already says the same thing.
- **Stay in your lane.** Don't install tools, change repository or GitHub settings, set secrets or variables, edit the plugin's skills (anything specific to the repository belongs in the config), delete files or commit. With the user's OK you may write the three files above, and no other workflow, rename `.claude/beads-config.md`, and a v1 stub moving to v2, with `git mv`, and add `.claude/worktrees/` to `.gitignore`. The one exception to deleting is what `bd init` wrote: with the user's OK you may replace its parts of `AGENTS.md`, remove its block from `CLAUDE.md`, remove its hook from `.claude/settings.json`, remove its git hooks and unset the `core.hooksPath` that points at them, and remove the files that hold nothing but its content, with `git rm` wherever git can restore them. With the user's OK you may also pin Dolt auto-push off in `.beads/config.yaml`, adding or changing only its lines. Leave everything the repository wrote itself as it is.

The steps run in order, and each uses only what the steps before it found. What only some repositories need is in files next to this one, each read where its condition arises. The scripts in `scripts/` only read; run them from the repository as `bash <this skill's folder>/scripts/<name>.sh`.

## Step 1 — Find what's there

Gather these facts before asking anything.

- **The environment.** Run `bash <this skill's folder>/scripts/check-env.sh`. It prints one line per check or fact: `pass`, `fail` with what to do, `n/a` with why, `unknown` where it couldn't read something, and `info` for a fact the steps below use. It checks `bd` (installed, a database here, and the commands and flags the skills use), `python3`, `gh` (signed in, with access to this repository, and the same repository as `origin`), the worktree ignore rule, the plugin settings and whether `.beads/config.yaml` pins Dolt auto-push off, and lists the config files, the review workflow callers, what `bd init` wrote (its git hooks and each `core.hooksPath` among it), and the local skills and agents. Carry on past each `fail` and report it at the end, except one: when `gh` and `origin` point to different repositories, stop. When `bd` has no database here, also tell the user that `bd init` writes agent instructions, git hooks and Codex and Cursor files that this setup then offers to clean up, along with pinning Dolt auto-push off: in Step 5 if `bd init` has run by then, or else on the next `/iwol:setup`.
- **The plugin is loaded.** Look at the skills and agent types this session offers. The plugin's skills carry an `iwol:` prefix (`iwol:beads-decompose-plan`, `iwol:beads-implement`, `iwol:beads-summarize-and-test`, `iwol:beads-ship`, `iwol:grill-me`, `iwol:digest-plan`, this one, and any others it ships; `iwol:run-side-quest` and `iwol:beads-run` aren't listed at all, since their `disable-model-invocation` setting hides them from Claude, so never take their absence as a sign). Its eight worker agents are `iwol:bead-<model>-<effort>`, for each `<model>` in `opus`, `sonnet` and each `<effort>` in `low`, `medium`, `high`, `xhigh`; beads-implement dispatches every bead to one of them. If any are missing, the plugin isn't enabled, or this session started before it was. The fix is enabling it (Claude Code needs the `iwol` marketplace registered on this computer, as the README of `it-works-on-local-dev/skills` describes, and Step 5 writes the repository's setting), then `/reload-plugins` or a new session. Carry on with the other steps either way, and report it at the end.
- **Plugin settings.** Read `.claude/settings.json`, if there is one; check-env.sh only searches its text. The plugin is enabled for everyone who clones the repository when it has `"enabledPlugins": {"iwol@iwol": true}`. If it doesn't, propose it:
  - no file: create one holding only `{"enabledPlugins": {"iwol@iwol": true}}`;
  - a file without it: merge `"iwol@iwol": true` into its `enabledPlugins`, adding that key if needed, and keep every other key and every other plugin's entry as it is;
  - a file that isn't valid JSON: show the error and leave it alone.

  Never add `extraKnownMarketplaces`: the marketplace's source differs per machine, a local clone on one and GitHub on another. If the file already has an entry for `iwol` there, point it out and suggest removing it. `"iwol@iwol": false` in `.claude/settings.local.json` turns the plugin off in this checkout only, so tell the user.
- **Existing config:**
  - `.claude/iwol-config.md` exists: this is a re-check. Compare it with what Steps 3 and 4 find, and propose only the differences.
  - `.claude/beads-config.md` exists, alone or beside it: read `migration.md`, next to this file, now. It covers the migration and a repository that has both.
  - Neither: write a new config from the template.
- **The review workflow callers:** each workflow in `.github/workflows/` with a job whose `uses:` names a workflow path ending in `/.github/workflows/code-review.yml` (v2) or `/.github/workflows/claude-code-review.yml` (v1), whatever owner, repository or ref, as check-env.sh lists them.
- **The review workflow's own repository.** If `.github/workflows/code-review.yml` or `.github/workflows/claude-code-review.yml` is triggered by `on: workflow_call`, that file is the reusable review workflow itself, and the repository reviews its own PRs through a separate local stub that calls it by its path (`uses: ./.github/workflows/code-review.yml`, or `claude-code-review.yml` before v2). check-env.sh says so; the steps below call this the review workflow's own repository.
- **Local copies of what the plugin ships.** A local copy loads beside the plugin under its bare name, so the session offers two versions of the same skill or agent. When check-env.sh lists anything in `.claude/skills/` or `.claude/agents/`, read `local-copies.md`, next to this file, for which of them are copies. This skill deletes none of them.
- **What `bd init` wrote.** When check-env.sh's `bd init` lines name any of bd's content (any line but `nothing found`), read `bd-init-cleanup.md`, next to this file, now. It says how to tell bd's content from the repository's own, and what the cleanup proposes.
- **Dolt auto-push.** When check-env.sh's `bd auto-push off` line is `fail` or `unknown`, read the *Pinning Dolt auto-push off* section of `bd-init-cleanup.md` now. It says what to add or change in `.beads/config.yaml`, and why.

## Step 2 — Ask which reviewer

Ask one question: which reviewer does this repository use?
1. **The public review workflow** in `it-works-on-local-dev/code-review`, which reviews with Claude, Codex, Antigravity or a mix, and which the repository calls from a stub this skill writes.
2. **Another review bot.**
3. **None.**

On a re-check, a migration, or wherever a review workflow caller is already in place, infer the answer first and ask the user to confirm it rather than asking afresh:
- a review workflow caller, usually the stub `code-review.yml` (`claude-code-review.yml` from v1): the first answer, whatever owner, repository or ref its path names today. A stub that still calls the workflow from its old home counts too, and Step 4 proposes the public path in its place. In the review workflow's own repository, the local stub that calls it by its path counts the same;
- otherwise, the existing or old config's Review section describes another bot: the second;
- it says `Reviewer: none`: the third;
- nothing to infer from: ask.

The answer decides Step 4: only the first writes a stub and checks the review secrets and app. If the user picks the second or third while a workflow still calls the review workflow, say that it keeps reviewing PRs until they remove it; this skill deletes nothing.

## Step 3 — Work out the config, except its Review section

Follow the sections of `config.template.md`, in this skill's folder; Step 4 fills the Review section, since it depends on the stub. For each value, note where it came from.

- **Checks:**
  - Read the build scripts (`package.json`, `Makefile`, `pyproject.toml` or similar) and the CI workflows (`.github/workflows/`).
  - The full check is what CI runs, as one local command if the repository has one.
  - List any other suites CI runs, such as database or end-to-end tests, and when they're needed.
  - Note anything that hides failures, such as a recursive test run that stops at the first failing package.
  - **Format** and **Format check:** propose them from the build scripts: the script that rewrites files into the format (`format`, `fmt`, `prettier:write` or similar) and the one that only checks it (`format:check`, `prettier`, `fmt:check` or similar), or the equivalent targets in a `Makefile` or other build file. Write each as a command with the package manager the repository uses (`packageManager` in `package.json`, else the lockfile: `pnpm format`, `npm run format`, `yarn format`). A script that both rewrites and checks, or one you can't tell apart, isn't a match: ask. `none` when the repository has no formatter. Mark them as inferred. For reference: a pnpm repository might format with `pnpm format` and check with `pnpm format:check`; an npm one might format with `npm run format` and check with `npm run prettier`.
  - **Post-wave refresh:** propose a command only when the repository shows a derived artifact that a command refreshes, such as a committed knowledge-graph or index output directory with its refresh script, or a hook that runs that script. Name the evidence. Otherwise ask the user, defaulting to `none`. The output it refreshes is a generated file too, so it gets a row in Generated files.
  - On a re-check, or a migration whose old file already has these three lines, compare them with what the above finds and show the current values for the user to confirm.
  - **Acceptance check:** propose a command only when the repository shows tests that exercise behaviour from outside the code: an end-to-end, API or integration suite with its own script or target (`e2e`, `test:e2e`, `test:integration`, `acceptance`, a Playwright or Cypress config, a test project named for integration or acceptance tests, or similar). Name the evidence and mark it as inferred. Take the "written as" pointer from where the repository's instructions (`AGENTS.md`, `CLAUDE.md`, `docs/`) say how such tests are written, or `not documented`. Otherwise write `none`, without asking, unless the user turns unattended runs on (below). When the same suite is already part of the full check, still name it here: this line is how the skills find the acceptance tests among the checks. On a re-check of a config without the line, add it the same way.
- **Generated files:**
  - Look for lockfiles (`pnpm-lock.yaml`, `package-lock.json`, `yarn.lock`, `poetry.lock`, `Cargo.lock`, `go.sum` and the like).
  - Look for generated code: files with a "generated" header, scripts named like `codegen`, `generate` or `*:types`, and anything CI checks for drift.
  - For each, record what makes it need rebuilding, the rebuild command, and how to restore the wave branch afterwards.
  - **Ships**, for each: `with each bead PR` by default. Propose `once per wave` for output that nearly every bead changes and that no bead's PR needs in order to pass CI, such as the knowledge-graph or index directory the post-wave refresh rebuilds: carried on every bead PR, it makes each merge conflict with the rest. Name the evidence, mark it as inferred, and ask. A lockfile always ships with each bead PR, since a bead that changes a manifest needs it. On a re-check, or a migration, of a table without the Ships column, propose adding it: `once per wave` for a row whose text already says bead PRs leave the file out, and `with each bead PR` for the rest.
  - Note whether CI installs with a frozen lockfile.
- **Local services:** databases, emulators, Docker Compose files and dev servers. Record how to start each one, anything to know before resetting it, and where ports are documented.
- **Files to leave alone:** run `git status --short` and ask which of the untracked files are always there.
- **Principles:** ask who reads the plans and digests, and what to explain for them, for the `Reader:` line. Add a rule only when the user names one, and never invent any; the template gives the test a line has to pass. On a re-check of a config with no Principles section, propose adding it with the `Reader:` line alone.
- **CI** and **Releases:** read what the repository shows, propose it marked as inferred, and ask only for what it doesn't show. Explain each line you ask about with the template's wording. On a re-check, or a migration whose old file already has them, compare the current values with what's found and show them for the user to confirm.
  - CI: list `.github/workflows/` and read each workflow's `on:` triggers and `jobs:`. The workflows that run on `pull_request` are the candidates; propose the gating one and the job or jobs a PR has to pass (for example `ci.yml`, jobs `check` and `database`, or `ci.yml`, job `check`), using each job's `name:` as the check shows it, or its job ID when it has none. Leave out the review stub's file (`code-review.yml`, or `claude-code-review.yml` on v1), every review workflow caller (Step 1), and any workflow that only labels, comments or releases. If several workflows could gate, say which you chose and why, and ask. A job that calls a reusable workflow shows as `<job> / <inner job>`: give the name as the PR's checks list it. "CI: none" if no workflow runs on PRs.
  - `Runs on`: `hosted`, or `self-hosted: <how to tell a queued job is waiting for one, and where recovering a stuck run is documented>`. Look at the gating CI workflow the CI line names and its jobs, and follow the local reusable workflows those jobs call (`uses: ./.github/workflows/…`); a review workflow's jobs don't count. Propose `hosted` when every gating job's `runs-on:` names GitHub-hosted labels (`ubuntu-latest` and the like). Propose `self-hosted` when a gating job's `runs-on:` names `self-hosted` or another label that isn't GitHub-hosted, reads a repository variable that names the runner (`vars.…`), or reads a runner-picking job's output: a variable that something outside the workflow keeps pointing at the repository's own runners while they're online, and a job that picks one of them, falling back to GitHub-hosted ones when none is online, are two ways a repository ends up on self-hosted runners. Then fill in the rest of the line from the repository's docs (`AGENTS.md`, `CLAUDE.md`, `docs/`, `README`), or ask the user what they don't say. On a re-check, an old `picker` value becomes `self-hosted: …`, filled in the same way.
  - `Recovering a stuck run`: where the repository's docs (`AGENTS.md`, `CLAUDE.md`, `docs/`, `README`) say how to recover a stuck or queued CI run, such as a CI runners section. If they don't say, ask, defaulting to `none`.
  - `Waiting for CI`: `20 minutes`; nothing to ask. On a re-check or a migration, a config that still carries the old wait loop (a `bash` block that polls `gh run list`) is valid, and `/iwol:ship` keeps working with it: offer to replace it with this line, showing the change, with the loop's own length in minutes (its number of passes times its `sleep`) when that's longer than 20, and replace it only on the user's yes.
  - Releases: when a workflow has a step that `uses:` an action ending in `/release-please-action` (under `googleapis/` or `google-github-actions/`) or runs the `release-please` CLI, or the repository has a `release-please-config.json` or `.release-please-manifest.json`, read `releases.md`, next to this file, and fill the section as it says. With none of these and no workflow that looks like a release flow, propose `Releases: none`. If the repository releases some other way (another release tool, a manual tag, a publish workflow), tell the user the Releases section only describes release-please flows, and ask what to record: `none`, or a short description of their flow.
- **Git and GitHub:**
  - **Base branch:** `gh repo view --json defaultBranchRef`.
  - **Worktree setup:** look for a section in the repository's instructions (`AGENTS.md`, `CLAUDE.md`, `docs/`) on preparing a new worktree, such as installing dependencies, copying env files or generating code, and ask the user to confirm it. `none` if there isn't one. `/iwol:implement` and `/iwol:beads-implement` follow it in each worktree they create. Clean-up isn't asked for: `/iwol:ship` removes a merged PR's worktree itself. An old config's **Worktree setup and clean-up** line becomes this line, keeping its pointer only if that section covers setup.
  - **Merge method:** `merge` or `squash`; the skills never rebase-merge. Run `git fetch origin`, then `bash <this skill's folder>/scripts/merge-facts.sh <base>`. It reads four things: which merge methods GitHub allows, and `delete_branch_on_merge`; whether the base branch requires linear history, in its rulesets or its branch protection, which rules out `merge`, since a merge commit isn't linear, but not `squash`; which methods a ruleset's `pull_request` rule ("Require a pull request before merging") allows, which can forbid `merge` or `squash` even when the repository settings allow it; and how recent PRs landed on the base branch itself, not on whatever is checked out, following first parents so that merges inside feature branches, such as "Merge main into feature", don't count; a PR squashed on GitHub ends its subject with ` (#<n>)` by default. Its `methods left` line is what the first three leave. Where a fact reads `unknown`, a call was refused or the token can't see a setting (GitHub returns `null` without push access): say so and ask the user, and don't treat the methods as unrestricted, or as off.

    If only one of `merge` and `squash` is left, that's the method. If both are, recent history decides when it's consistent; ask when it's mixed, when there's none, or when it disagrees with an old config. If neither is (only rebase merges allowed, or linear history required with squash merges off), tell the user the skills can't merge here as written. Then:
    - for `merge`, the subject and body format, from the recent merge commits the script prints; confirm it with the user;
    - for `squash`, whether GitHub deletes branches: `delete_branch_on_merge` true gives "GitHub deletes the branch on merge", false gives "the skill passes `--delete-branch`".
  - **Merge queue:** the skills merge each PR directly and never use auto-merge, so a merge queue on the base branch doesn't fit them. When merge-facts.sh's `merge queue` line says the base branch has one, tell the user the merge stage won't work here as written.
  - **PR title format:** ask the user: `free`, or `conventional commit` (titles like `feat: …`, usually because release-please builds the changelog from them). On a re-check, show the current value and ask the user to confirm it.
  - **Merge order:** rules such as database migrations by timestamp. Ask the user.
  - **Auto-merge:** always `never`.

  If there's no GitHub repository to ask (no `origin`, or `gh repo view` fails), say so, take these values from the old config or the user, and mark them unconfirmed.
- **Unattended runs:** ask the user one question, alongside the others: whether `/iwol:beads-run` should be able to take waves from implementation to merged PRs with nobody answering. Explain it with the template's wording, and default to no. Never turn it on because the repository looks ready for it: it hands the merge decision to the config.
  - **No:** the section is the one line `Unattended runs: off`. Writing it down means a later re-check doesn't ask again; it shows the current value for the user to confirm instead.
  - **Yes:** ask for the section's other lines, proposing a value for each and explaining it with the template's wording:
    - **Steps nobody automated:** propose `stop`.
    - **Merge without a person:** propose `when clean` only when Step 2's answer names a reviewer and the config names CI; with "Reviewer: none" or "CI: none", write `never` and say why.
    - **Always needs a person:** propose the paths the repository shows that carry more risk than a review covers: its migration directories (the ones the Releases section lists), infrastructure and deployment code (`infra/`, `terraform/`, `deploy/`, `.github/workflows/` and the like), and anything its instructions mark as sensitive. Mark them as inferred, and ask what to add.
    - **Ship runs per wave:** propose `8`.

    Then check what an unattended run depends on, and report each gap in Step 5, without turning the section off for it:
    - **Acceptance check: none** — every test step will be one the session runs by hand or one that waits for a person. Ask whether the repository has acceptance tests the Checks step missed.
    - **No run on the base branch.** Read the CI workflow's `on:` triggers: if it doesn't run on pushes to the base branch, or a `paths` filter can skip them, no run checks a merged wave, and each wave's close waits for a person.
    - **The reviewer and the workers are the same model.** Reviews do more when another engine writes them than the one that wrote the code. Under the public review workflow, where the stub's `default-reviewer` is `claude`, say that a Codex or Antigravity default gives an unattended run an independent reviewer, and leave the stub as it is unless the user asks.
    - **The base branch doesn't require its checks.** Read its required status checks, from the same rulesets and branch protection calls **Merge method** uses. If the gating jobs aren't required there, say that nothing on GitHub's side stops a merge when a run misreads a check, and that requiring them is the user's to set.

## Step 4 — The reviewer: the stub and the Review section

Fill the config's Review section by Step 2's answer. On a re-check, compare the existing section with what this gives in substance only.

- **The public review workflow:** read `review-workflow.md`, next to this file, and follow it. It gathers the review facts, works out the stub, writes the Review section's facts from the stub, and says what to report about the review secrets and app.
- **Another review bot:** look at recent merged PRs (`gh pr list --state merged --limit 10`), with their reviews, comments and reactions, and write the template's full form, with that bot's signals under its labels: its REST and GraphQL logins, when it reviews and how a review is requested, its in-progress and clean signals and whether it leaves a formal GitHub approval, how findings arrive and how to count rounds, any usage-limit message, and the rules file it follows. The facts, **Review workflow ref:** among them, belong to the public review workflow: write none of them. Ask the user what the history doesn't show. If the history shows no bot reviewing PRs, ask the user which bot it is, or whether the answer is really none.
- **None:** the section is `Reviewer: none`. Tell the user what that means for the other skills: a PR is clean once its CI passes and every review thread from people is answered, and merging needs the user's explicit yes.

With another review bot or none, write, replace and propose no stub, check no review secrets, and say both in the report.

## Step 5 — Show, save and hand over

1. Show what you'd write, file by file, marking the values you inferred rather than read directly and anything the user should confirm:
   - the config: in full when it's new, only the differences on a re-check (a migration's as `migration.md` says);
   - `.claude/settings.json`, as the whole file would read;
   - the stub, when Step 4 writes one;
   - the `.gitignore` line;
   - the `bd init` cleanup. First look for bd's content again, since the user may have run `bd init` after Step 1 told them to: run check-env.sh again, and if its `bd init` lines now name any of bd's content, read `bd-init-cleanup.md` if you haven't, and show the cleanup as it says. Nothing found, nothing shown;
   - the `.beads/config.yaml` change that pins Dolt auto-push off, when that second run's `bd auto-push off` line still fails or reads `unknown`, as `bd-init-cleanup.md` says.

   Save each on the user's yes; one yes can cover several if the user says so.
2. Report what's ready and what's missing:
   - whether the plugin is loaded, and if not, why and the fix;
   - each file, written or left as it was;
   - `bd`, `python3`, `gh` and the worktree ignore rule, as check-env.sh found them;
   - the `bd init` cleanup, as `bd-init-cleanup.md` says, or, when `bd init` hasn't run yet (`bd` isn't installed, or has no database here), that the next `/iwol:setup` offers it;
   - bd's git hooks: whether the files in `.beads/hooks/` were removed and each `core.hooksPath` unset, with the command that puts it back, or left as they were, which the user chose when a kept hook file has the repository's own lines, and any `core.hooksPath` of the user's own, left alone;
   - Dolt auto-push: off already, pinned off now, or left as it was, or, with no `.beads/config.yaml` yet, that the next `/iwol:setup` checks it;
   - the reviewer the user chose, and with none, what that means for the other skills (Step 4);
   - for the public review workflow, what `review-workflow.md` reports: the stub and which version it calls, the review secrets, the variable and the app; otherwise that they weren't checked because the repository uses another review bot or none;
   - anything that stops the merge stage working as written: no usable merge method, or a merge queue;
   - unattended runs: off, or on with what a run merges by itself, what always waits for a person, and each gap Step 3 found;
   - the local copies to delete, as `local-copies.md` says.
3. If the plugin wasn't loaded, tell the user to reload the plugins or start a new session once it's enabled: agent definitions only load when a session starts. Give the command in a `text` block:

   ```text
   /reload-plugins
   ```

4. Suggest committing the config, the settings, the stub, the `.gitignore` change, the `bd init` cleanup and the `.beads/config.yaml` change together, along with deleting the local copies. Don't commit.
5. Give the next steps:
   - `/iwol:grill-me` to settle a plan's open questions, if it has any, then `/iwol:digest-plan` for the go/no-go on the plan;
   - `/iwol:beads-decompose-plan <path to plan>`, once per plan;
   - then for each wave: `/iwol:beads-implement <sub-epic id>`, `/iwol:beads-summarize-and-test <sub-epic id>` in a new session, and `/iwol:beads-ship <sub-epic id>` in a new session, whose runs each end by offering the next run, here or in a new session, until the wave closes;
   - only when the config turns unattended runs on: `/iwol:beads-run <epic id or sub-epic id>`, from a session started in the main checkout, to run those three stages for a wave, or for every remaining wave of an epic, with nobody answering (name it here even though the session doesn't list it, as in Step 1);
   - for work that isn't a wave: `/iwol:implement <description>`, from a session started in the main checkout, to do it in its own named worktree, then `/iwol:summarize-and-test` to test it and `/iwol:ship` to ship it;
   - `/iwol:run-side-quest <bead id or prompt>` to do one small task in a worktree of its own and leave it committed on a local branch, which `/iwol:implement <branch>` and `/iwol:ship` pick up later (name it here even though the session doesn't list it, as in Step 1);
   - any other `iwol:` skills this session offers, such as `/iwol:create-release`.
