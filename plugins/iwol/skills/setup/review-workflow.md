# The public review workflow

Read this from Step 4 when Step 2's answer is the public review workflow in `it-works-on-local-dev/code-review`. Its parts run in order, each using only what the ones before it produced: the review facts, the stub, the config's Review section, then the secrets and the app for the report.

When the existing stub, or in the review workflow's own repository its local stub, calls `claude-code-review.yml` (v1) or has a `pick` job, also read `legacy-stubs.md`, next to this file, before *The stub*. It says where each part below differs for such a stub.

Contents: *Review facts* · *The stub* (what's there, the ref and the interface, engines and credentials, the other options and inputs, the template) · *The Review section* · *Secrets and the app* · *In the report*

## Review facts

Run `bash <this skill's folder>/scripts/check-env.sh --review`. With no GitHub repository it checks nothing and says so: skip *Secrets and the app* too, and say so in the report. Otherwise it prints, reading names only and never values:

- the names of the repository's secrets and variables, and of the organisation secrets and variables shared with it: *the name lists* below. A list it couldn't read shows as `unknown`: say which list you couldn't read instead of calling its names missing;
- the repository's visibility;
- the review bot's logins from PR history: the bots that posted a comment with a `Reviewed head: ` line, as the review app's summaries end. *The bot's login* below is the one there.

## The stub

In the review workflow's own repository, write, replace and propose nothing, for neither the reusable workflow file nor its local stub: report that the stub doesn't apply here, go on to *The Review section*, and take what this part would settle from the local stub that calls the workflow by its path. The workflow's defaults there come from the local reusable workflow file: `bash <this skill's folder>/scripts/review-interface.sh --local .github/workflows/code-review.yml` (or `claude-code-review.yml`, whichever it is); if that fails, treat it as exit 2 under *The interface*.

Everywhere else, the stub is `.github/workflows/code-review.yml`, calling the workflow at v2, from *The stub template* below. First check what's there, in that file, in `claude-code-review.yml` and among the review workflow callers Step 1 found:

- **A stub file has a job whose `uses:` names a workflow path ending in `/.github/workflows/code-review.yml` or `/.github/workflows/claude-code-review.yml`**, whatever owner, repository or ref: this is a re-check of the stub. The path tells its version: `code-review.yml` is v2, `claude-code-review.yml` is v1.
  - If the path isn't `it-works-on-local-dev/code-review/.github/workflows/<its file>`, as with a stub still pointing at the workflow's old home, propose the public path in its place, at the ref *The ref* settles.
  - Compare its inputs, its `secrets:`, the `review` job's `runs-on` and, where the stub still has a `pick` job, that job, with what the items below work out, the engine and credential words in its `issue_comment` comment with what *Engines* gives, and also its workflow `name:` and the `review` job's `name:` with *The stub template*. Propose only the differences, including `Code Review` and `Reviewer` where they differ, so the stub's check is `Reviewer / Claude`, the name the PR skills look for. If the user declines the change, the config's `Reviewer:` fact adds the template's sentence naming both the existing job and its workflow (*The Review section*).
- **It's a full review workflow of its own**, with its own steps rather than one job calling the review workflow: say the stub will replace it, and ask before going on. Its commands for installing, formatting, linting and type checks are a good source for the `checks` snippet.
- **Another workflow already calls the review workflow**, a review workflow caller other than the stub itself: say so and ask. A second caller would review every PR twice. If you keep that caller, its job's `name:`, or its job ID when it has none, sets the check names, so the `Reviewer:` fact names that job and its workflow, as for a declined change above. Check its `secrets:` as the `secrets:` item below says, but only report what differs: that file isn't one this skill writes.

### The ref and the interface

Then work out the ref, the options and the inputs, in the order below.

- **The ref:** `v2` for a new stub, or one moving from v1; don't ask. `v2` moves to each compatible 2.x release, so the stub gets fixes and features without changing. The config's Review section records the ref the stub calls once saved. On a re-check, a v2 stub at `v2`: keep it. At another ref, such as `main` or a full tag like `v2.0.0`, show it and ask whether to keep it or move to `v2`: `main` gets every merged change before it's released, and a full tag none until it's moved by hand.

  What a kept ref pins, for the config's `Review workflow ref:` line: the major version comes from the workflow file the stub's `uses:` names (`claude-code-review.yml` is v1, `code-review.yml` v2). A tag such as `v2.1.0` or `v1.2.1` pins its own release. For a SHA, find the release tag on that commit: `gh api --paginate 'repos/it-works-on-local-dev/code-review/tags?per_page=100' --jq '.[] | select(.commit.sha | startswith("<sha>")) | .name'`, preferring a full `vX.Y.Z` tag to a moving `v1` or `v2`. Write the ref, then "pinning <release> (v<major>)", such as "pinning 1.2.1 (v1)". When no release tag is on the SHA, write "pinning a commit between releases (v<major>)"; for a branch, "the `<branch>` branch (v<major>)", which for `main` gets every merged change before it's released; and when the lookup can't run, the ref and its major version alone, "(v<major>)", saying so in the report.
- **The interface:** the inputs and secrets the stub passes must match what the workflow declares at that ref, which changes from release to release. Read it from the workflow's own repository: `bash <this skill's folder>/scripts/review-interface.sh <ref>`. It prints each input with its type and its default, or `required`, and each secret as required or optional. GitHub refuses to start a called workflow that is passed an input or secret it doesn't declare, so pass only what it lists, and every required one. Its defaults are the workflow's own: they apply wherever the stub leaves an input out, and the config's Review section names them. An input it lists that no item below names stays out of the stub.
  - Exit 3: the workflow file isn't at that ref, so a stub calling it there fails at startup on every PR.
  - Exit 2: it couldn't read the workflow (no network, no access, a refused call). Say so. Write the stub from the inputs and secrets the items below name, which the workflow at `v2` declares. For the defaults the Review section names, keep an existing config's values on a re-check, and otherwise use the last known defaults below; the report says they weren't checked against the workflow.

  **Last known defaults, used only when the interface can't be read** (the workflow at 2.2.0; when the script prints the interface, its defaults win): `package-manager` `npm`; `node-version-file` `.nvmrc`; `exclude-paths` and `review-app-slug` empty; `runs-on` `"ubuntu-latest"`; `default-reviewer` `claude`; Claude `opus` at `xhigh`; Codex `gpt-6.1-sol` at `xhigh`; Antigravity `gemini-4-neon` at `xhigh`; each `default-<engine>-credential` `auto`; `approve` `false`. On v1, `default-model` `opus`, `default-effort` `xhigh` and `default-credential` `auto`.

### Engines and credentials

- **Engines:** ask which engines the repository's reviews may use, any of Claude, Codex and Antigravity, as a multi-select. Antigravity arrived in 2.2.0, so at a ref other than `v2` and `main` (a full tag or SHA the user kept, above), offer it only when the workflow at that ref declares it: the interface lists `default-antigravity-model`. When it doesn't, leave Antigravity out of the question and the stub, write the config's `Antigravity defaults:` as `can't be used here`, say that moving the stub to `v2` adds it, and on a re-check propose removing any Antigravity secret or input the stub passes, since every review fails at startup with them. When the interface couldn't be read there (exit 2 or 3), say so and ask the user whether the workflow at that ref has Antigravity, offering it only on a yes. Say that Antigravity (Google's `agy` CLI, with Gemini models) is experimental in the workflow, and that an Antigravity review runs agy in Docker, so the review runner needs a Docker daemon: GitHub's Ubuntu runners have one, and a self-hosted runner must too. The answer sets which engines' secrets the stub passes. With more than one, also ask which one reviews when a `/review` line names neither an engine nor a model, the automatic first review included, and write `default-reviewer: codex` or `default-reviewer: antigravity` when it's one of those; leave the input out for Claude, its default. With one engine other than Claude, write `default-reviewer:` naming it: the default, `claude`, would have no credential, and every run would fail before the checks start. On a re-check, the engines whose secrets the stub passes, and its `default-reviewer`, are the answer.

  The engine and credential words in the stub's `issue_comment` comment, `[<engine words>]` and `[<credential words>]` in *The stub template*, name only what the stub as it will be saved can run, since a `/review` line naming an engine or a credential the stub doesn't pass gets a failure reply, and listing it would advertise a request that can't run:
  - **Engine words:** the engines for which the stub passes at least one of the two credentials the table below gives, as `claude`, `codex` and `antigravity`, in that order, joined with `|`, as in `[claude|codex]` for a stub with Claude and Codex secrets. With one engine, the words are that engine alone, still in brackets, as in `[claude]` for a Claude-only stub: the comment then names the engine that reviews, which a `/review` line may name but needn't. Leave out an engine the stub passes no credential for, even one the workflow at the ref declares.
  - **Credential words:** `sub` when the stub passes at least one engine's `sub` credential, and `api` when it passes at least one engine's `api` credential, in that order, joined with `|`, still in brackets: `[sub|api]`, or `[sub]` for a stub that passes only `CLAUDE_CODE_OAUTH_TOKEN`. They cover the engines together, so where engines pass different credentials, a line pairing an engine with a credential only another engine has still fails; the comment doesn't try to say which pairs run.
  - Under `secrets: inherit`, both follow the secrets the name lists show set, as for the `Secrets passed:` fact.
  - On a re-check, a comment that lists an engine or credential the stub doesn't pass, or leaves out one it does, is a difference to propose (*The stub*), including when this item or the credential items below remove an engine's secrets.

Each engine has two credentials, each passed as a secret of its own, which a `/review` line picks between with `sub` and `api`:

| Engine | `sub` | `api` |
| --- | --- | --- |
| Claude | `CLAUDE_CODE_OAUTH_TOKEN` | `ANTHROPIC_API_KEY` |
| Codex | `CODEX_AUTH_JSON` | `OPENAI_API_KEY` |
| Antigravity | `ANTIGRAVITY_AUTH_JSON` | `GEMINI_API_KEY` |

Each is optional to GitHub, though the `default-reviewer`'s engine needs at least one of its two, or every run fails early. An engine's `default-<engine>-credential` input (`auto`, `sub` or `api`) picks the one a review of that engine uses when its line names neither. Its default, `auto`, takes the one credential the stub passes, and the API key whenever both are passed. So with both of an engine's credentials passed, ask which one a review of that engine uses when its line names neither, and write `default-<engine>-credential: sub` or `api` under `with:`; with one, leave the input out, since `auto` takes that one.

- **Claude credentials** (when Claude is one of the engines):
  - **Which credentials:** ask which Claude credential the repository's reviews will use: the Claude Code OAuth token (`CLAUDE_CODE_OAUTH_TOKEN`, for example from `claude setup-token`), an Anthropic API key (`ANTHROPIC_API_KEY`), or both. The question says what both means: each `/review` line can pick one (`sub` or `api`), and a default is asked next. Propose the answer from the stub's `secrets:` on a re-check, otherwise from which of the two the name lists show set, both when both are; with neither set, ask without a proposal. A stub on `secrets: inherit` names neither and passes every credential that's set, so there the proposal comes from the name lists, and an answer that leaves out a credential that's set takes effect only with the named block below: say so if the user keeps `inherit`. The answer sets the stub's `secrets:`, the secrets *Secrets and the app* reports missing, and the config's `Secrets passed:` and `Claude defaults:` facts.
  - **The default Claude credential:** asked as above when the user chose both credentials, and also when the stub stays on `secrets: inherit` while both are set; under `inherit` with only one set, leave `default-claude-credential` out. The question says why the line matters: without it every Claude review that names no credential, the automatic first review included, runs on the API key. On a re-check, the stub's value is the answer, and where this item applies a missing or `auto` value is asked about. Propose a change where it names a credential the stub doesn't pass, since every review that names no credential then fails.
- **Codex credentials** (when Codex is one of the engines): `OPENAI_API_KEY` (`api`), the recommended route, and `CODEX_AUTH_JSON` (`sub`), the `auth.json` of a stored ChatGPT login. OpenAI allows the stored login only in private repositories, so where the visibility is `PUBLIC`, pass only `OPENAI_API_KEY`, ask nothing about `sub`, and on a re-check propose removing a `CODEX_AUTH_JSON` the stub passes. Elsewhere, ask which to pass, proposing `OPENAI_API_KEY`, and say that a stored login goes stale after about 8 days and must then be stored again by hand, and that one login mustn't serve concurrent jobs. With both, ask the default as above (`default-codex-credential`). Point the user at the *Codex credentials* section of `docs/CODEX_ENGINE.md` in `it-works-on-local-dev/code-review` for storing either one.
- **Antigravity credentials** (when Antigravity is one of the engines): `GEMINI_API_KEY` (`api`), the route Google documents for automation, and `ANTIGRAVITY_AUTH_JSON` (`sub`), a stored Google sign-in to agy. The stored sign-in is for private repositories only, so where the visibility is `PUBLIC`, pass only `GEMINI_API_KEY`, ask nothing about `sub`, and on a re-check propose removing an `ANTIGRAVITY_AUTH_JSON` the stub passes. Elsewhere, ask which to pass, proposing `GEMINI_API_KEY`, and say that the stored sign-in relies on files agy keeps today, not an interface Google offers, so an agy release may break it; that it must be the user's own sign-in, never serving other people's reviews; and that when it stops working it must be stored again by hand. With both, ask the default as above (`default-antigravity-credential`). Point the user at the *Antigravity credentials* section of `docs/ANTIGRAVITY_ENGINE.md` in `it-works-on-local-dev/code-review` for storing either one.
- **`secrets:`:** the `review` job's block in *The stub template*, which passes secrets by name: `REVIEW_APP_PRIVATE_KEY` always, plus the engine credentials the user chose (above). Never pass `RUNNER_STATUS_TOKEN` to the `review` job: the workflow doesn't declare it, and only a `pick` job an older stub still has takes it. Never write `secrets: inherit`: the stub calls the workflow at a tag its owners can move, and `inherit` would hand it every repository and organisation secret, not just the ones it needs. On a re-check:
  - `secrets: inherit`, the form stubs had before: it still works, so it isn't a failure. Propose the block, saying it keeps the repository's other secrets away from a workflow called at a moving ref. If the user declines, leave it and say so in the report.
  - A block that leaves out `REVIEW_APP_PRIVATE_KEY`, or both credentials of the default reviewer's engine: the review can't run, so propose replacing the block.
  - A block that passes `RUNNER_STATUS_TOKEN`, or any other secret the workflow doesn't declare, to the `review` job: GitHub won't start the workflow (*The interface*), so propose removing it (it belongs to the `pick` job, where an older stub still has one).
  - A block that reads a secret from another name, such as `CLAUDE_CODE_OAUTH_TOKEN: ${{ secrets.CLAUDE_TOKEN }}`: keep that mapping, and check that name in *Secrets and the app*.

### The other options and inputs

- **Self-hosted runners:** ask whether the review's jobs should run on the repository's own self-hosted runners, defaulting to no. With no, the stub has no `pick` job and passes no `runs-on`, so the workflow's checks and review jobs run on GitHub-hosted runners; on a re-check, a `pick` job the stub still has is removed along with the `review` job's `needs: pick` and `runs-on`. With yes, read `self-hosted-runners.md`, next to this file, for the `runs-on` the `review` job passes. On a re-check, a stub that passes `runs-on` means yes.
- **Mentions:** ask whether the bot should respond to mentions of its login in PR comments, so a thank-you to `@<slug>` earns a 🎉 reaction; a `/review` line is what asks for a review, with or without the slug. Default no, so without it mentions are ignored. With yes, the stub passes `review-app-slug` with the bot's login without `[bot]`: the bot's login from *Review facts* where the repository has one, else ask for it. With no, leave the input out. On a re-check, a stub that passes `review-app-slug` means yes.
- **`package-manager`:** `pnpm` when `package.json`'s `packageManager` field starts with `pnpm@`, otherwise `npm`. If the field names another package manager, or there's a `pnpm-lock.yaml` without the field, tell the user and ask: the workflow sets up only npm and pnpm.
- **`node-version-file`:** leave it out when `.nvmrc` exists, since that's the default. Otherwise ask which file holds the Node version, such as `.node-version`. The workflow sets Node up from it, so the file must exist.
- **`exclude-paths`:** ask which paths to leave out of the diffs the reviewer reads, one per line, such as a generated output directory like `dist`. Offer the generated directories from the config's Generated files as candidates. Leave the input out when there are none.
- **`checks`:** propose a snippet from the repository's own scripts, or the old review workflow's commands, and ask the user to confirm or change it. Each line is `run_step <setup|check> <name> <command…>`, with `<name>` a single word, since it names the step's output file. A name may use only letters, digits, `.`, `_` and `-` (no `:`, `/` or spaces, so `format-check` rather than `format:check`). Each `<name>` must be unique across the snippet and must not be `summary`: the workflow reports a bad name, a repeated name, or `summary`, as a FAIL line and skips the step.
  - Each `run_step` line wraps exactly one simple command, because the workflow runs `"$@" > "$CHECKS_DIR/<name>.txt"`. Use no `&&`, pipes, redirects or `VAR=value` prefixes. `run_step check full actionlint && claude plugin validate .` wraps only `actionlint`: the second command runs outside `run_step`, gets no summary line, and if it fails the step's `bash -e` stops the checks there: `full` still reads pass, and the steps after it show as unavailable. `run_step setup gen FOO=1 npm run gen` runs `FOO=1` as the command and fails. Split a compound command into separate steps, wrap it as `bash -c '…'`, and `export` variables at the top of the snippet.
  - `setup` steps prepare the checks: installing (`npm ci`, or `pnpm install --frozen-lockfile`) and generating code the checks need. They add a summary line only when they fail.
  - `check` steps are what the reviewer reads instead of guessing at formatting, lint or type errors: usually the format check, lint and typecheck, as CI runs them. Each always adds a pass or FAIL line. Leave tests to CI unless the user wants them here.
  - If a step needs environment variables, such as a dummy database URL for code generation, `export` them at the top of the snippet. The checks job has no secrets, so never put a real one there.
- **`review-app-client-id`:** always `${{ vars.REVIEW_APP_CLIENT_ID }}`.
- **Default models and efforts:** leave them out, so the workflow's own defaults (*The interface*) apply, unless the user wants others: `default-claude-model`, `default-claude-effort`, `default-codex-model`, `default-codex-effort`, `default-antigravity-model` and `default-antigravity-effort`. A Claude default such as `opus` is an alias for the newest such model the workflow's Claude Code knows. The workflow checks the Codex values on every run, Claude reviews included, so a Codex model must be a `gpt-` slug and its effort one of `low`, `medium`, `high`, `xhigh`, `max` and `ultra`; a Claude effort can't be `ultra`. It checks the Antigravity values on every run too, so an Antigravity model must be a `gemini-` name (one with an effort on the end, as `agy models` lists it, such as `gemini-4-neon-high`, sets that effort and replaces `default-antigravity-effort`), and its effort one of `low`, `medium`, `high`, `xhigh` and `max` that the model has: a model lacking it fails its reviews.
- **`approve`:** ask whether a clean review should also approve the PR, defaulting to no. The question's own text must say that the approval is only a visible signal, on any plan: whoever writes a PR can obtain it, so it must never count toward required reviews (a private repository on GitHub's Free plan can't require approvals anyway). Keep that in the question itself, not only in text around it, so it still shows when the questions are asked together in one form. With `approve: true`, a clean review submits a GitHub approval on the head it reviewed, and a later review that isn't clean dismisses it; a push leaves the approval in place until the next review. Write `approve: true` only when the user turns it on, and leave the input out otherwise. On a re-check, compare the stub's `approve` with the answer like any other input.
- **The `pull_request` trigger's branch** is the config's base branch.

### The stub template

`.github/workflows/code-review.yml`, calling the workflow at v2, in the shape of the stub in the README of `it-works-on-local-dev/code-review`. Fill in the base branch, the engine and credential words (*Engines*), the ref, the package manager and the `checks` snippet. Pass `REVIEW_APP_PRIVATE_KEY` and the engine credentials the user chose. Leave out `exclude-paths` when there are none, and add `node-version-file` or a default model or effort input under `with:` only as the items above say. Add `approve: true` under `with:` only when the user turned approvals on. The lines marked `[optional: …]` are written only when their condition holds; drop the marker comments themselves from the file you write:

- `runs-on`, with the comment above it, only when the user turned self-hosted runners on, with their own variable's name in place of the example if they have one, and with the `contains` form `self-hosted-runners.md` settles in place of the Dependabot comparison when other bots open dependency PRs, its bots named in the comment;
- `review-app-slug`, only when the user wants the bot to respond to mentions (*Mentions*);
- each engine credential line, for the credentials the user chose (*Engines and credentials*), and `CODEX_AUTH_JSON` and `ANTIGRAVITY_AUTH_JSON` never in a public repository;
- `default-reviewer`, only when the *Engines* item says to write it;
- `default-claude-credential`, `default-codex-credential` and `default-antigravity-credential`, only when the credential items say to write them.

```yaml
# This repository's pull requests are reviewed through the shared review workflow
# in it-works-on-local-dev/code-review. Written by /iwol:setup.
name: Code Review

on:
  pull_request:
    types: [opened, ready_for_review]
    branches: [<base branch>]
  # A comment line starting "/review [<engine words>] [model] [effort] [<credential words>]" asks for a fresh review
  issue_comment:
    types: [created]

jobs:
  review:
    # GitHub shows the called workflow's checks as "Code Review / Reviewer / <job>", the review job
    # named after its engine, as in "Code Review / Reviewer / Claude"
    name: Reviewer
    # The workflow posts through the review app's own token
    permissions:
      contents: read
    uses: it-works-on-local-dev/code-review/.github/workflows/code-review.yml@v2
    # Only the secrets the workflow declares, not every repository and organisation secret
    secrets:
      CLAUDE_CODE_OAUTH_TOKEN: ${{ secrets.CLAUDE_CODE_OAUTH_TOKEN }}  # [optional: Claude's sub credential]
      ANTHROPIC_API_KEY: ${{ secrets.ANTHROPIC_API_KEY }}  # [optional: Claude's api credential]
      OPENAI_API_KEY: ${{ secrets.OPENAI_API_KEY }}  # [optional: Codex's api credential]
      # [optional: Codex's sub credential, private repositories only] this comment and the line below
      # The stored ChatGPT login, which OpenAI allows only in private repositories
      CODEX_AUTH_JSON: ${{ secrets.CODEX_AUTH_JSON }}
      GEMINI_API_KEY: ${{ secrets.GEMINI_API_KEY }}  # [optional: Antigravity's api credential]
      # [optional: Antigravity's sub credential, private repositories only] this comment and the line below
      # The stored Google sign-in to agy, for a private repository and your own reviews only
      ANTIGRAVITY_AUTH_JSON: ${{ secrets.ANTIGRAVITY_AUTH_JSON }}
      REVIEW_APP_PRIVATE_KEY: ${{ secrets.REVIEW_APP_PRIVATE_KEY }}
    with:
      package-manager: <npm or pnpm>
      review-app-client-id: ${{ vars.REVIEW_APP_CLIENT_ID }}
      default-reviewer: <codex or antigravity>  # [optional: Codex or Antigravity as the default engine]
      default-claude-credential: <sub or api>  # [optional: both Claude credentials]
      default-codex-credential: <sub or api>  # [optional: both Codex credentials]
      default-antigravity-credential: <sub or api>  # [optional: both Antigravity credentials]
      # [optional: self-hosted runners] runs-on, from here...
      # The repository's own runners while they're online, GitHub-hosted otherwise: the runner
      # hosts keep the RUNS_ON_LINUX variable up to date. A /review on a PR from <Dependabot, or the
      # bots the check lists> runs its install and checks on GitHub-hosted runners, so a bumped
      # package never reaches ours
      runs-on: ${{ github.event.issue.user.login == 'dependabot[bot]' && '"ubuntu-latest"' || vars.RUNS_ON_LINUX || '"ubuntu-latest"' }}
      # ...to here
      review-app-slug: <the bot's login without [bot]>  # [optional: mentions]
      exclude-paths: |
        <path>
      checks: |
        run_step setup install <install command>
        run_step check <name> <command>
```

## The Review section

Write the template's facts for the shared review workflow, and none of its signal lines: the PR skills read the signals from `ship/shared-review-workflow.md` in the plugin and fill them in with these facts. Take each fact from the stub as *The stub* settled it (in the review workflow's own repository, from the local stub that calls the workflow by its path), from the interface the script printed, and from *Review facts*:

- **Reviewer:** the stub's file, and the bot's login, as in posting as `my-review-app[bot]` (GraphQL login `my-review-app`):
  - when the stub passes `review-app-slug`: `<slug>[bot]`, with GraphQL login `<slug>`;
  - otherwise, the review app's `<app>[bot]` login from PR history, the bot that posts the review summaries: the bot's login from *Review facts*, with the GraphQL login the same without `[bot]`;
  - **when that gives no login, ask the user for the review app's login, as a question of its own alongside the others.** That covers a repository with no PR history yet, or none the review app has posted on, and one where the lookup can't run at all: no GitHub repository (no `origin`, or `gh repo view` fails) or a refused call. If the app doesn't exist yet, ask for the login it will have, and point at `docs/SETUP.md` in `it-works-on-local-dev/code-review` for creating it (*Secrets and the app*).
  - Never save the Reviewer line with `<app>[bot]`, `<slug>` or any other placeholder in it, or with a login marked unconfirmed or left to fill in later. Never fill in a login you haven't read or been told;
  - where the stub keeps a review job not named `Reviewer` (`Claude` on v1), or a workflow not named `Code Review` (a declined change, or another caller kept, under *The stub*), the whole sentence the template adds to the line, "Its job is named `<job name>`, in the workflow `<workflow name>`.", naming both even when only one differs, each as GitHub shows it: the job's `name:`, or its job ID when it has none, and the workflow's `name:`, or its file path when it has none;
- **Review workflow ref:** the ref the stub calls the workflow at once saved: `v2` for a new stub or one moving from v1, `v1` for one the user kept on v1, or another ref the user kept, followed by what it pins, worked out as *The ref* says. Write this line whether or not the config has it yet. In the review workflow's own repository, where the local stub calls the workflow by its path with no ref, leave the line out, and on a re-check there propose dropping it;
- **Default reviewer:** the stub's `default-reviewer`, else `claude`;
- **Claude defaults**, **Codex defaults** and **Antigravity defaults:** for each engine the stub passes a secret for, its model and effort, the workflow's own (*The interface*) unless the stub sets `default-<engine>-model` or `default-<engine>-effort` (for Antigravity, a `default-antigravity-model` with an effort on the end, such as `gemini-4-neon-high`, gives the model without it and that effort, whatever `default-antigravity-effort` says), then its default credential: the stub's `default-<engine>-credential` when it's `sub` or `api`, otherwise the one `auto` takes (*Engines and credentials*). For an engine the stub passes neither secret for, and for Antigravity at a ref that doesn't declare it (*Engines*), write `can't be used here`;
- **Secrets passed:** the engine secrets the stub passes (with `secrets: inherit`, the ones the name lists show set);
- **Approve:** `yes` when the stub passes `approve: true`, otherwise `no`;
- **Picker job:** `no`, with no **Run names:** line. A stub that still has a `pick` job is in `legacy-stubs.md`, which says what to write for both;
- **Resolved findings count as clean:** ask the user, unless the existing or old config already says;
- **Review rules:** the existing or old config's answer, `none` included; otherwise `AGENTS.md` if the repository has one; otherwise ask.

Keep anything repository-specific an existing or old Review section says that still applies, as a line of its own after the facts, under no label of the full form: a `Clean:` line would make the PR skills read the whole section as the full form.

**A section in the long form.** A Review section for the shared review workflow written before the facts form, with its own `Clean:`, `Requesting a review:`, `In progress:`, `Usage limit:` and other lines, stays valid only while it still matches the stub: the PR skills read its lines as they are, and nothing else tells them what the stub does.

- While it matches the stub as it will be saved, offer the facts form on a re-check or a migration, showing the change, and write it only on the user's yes. If they decline, keep the section as it is.
- Once it no longer matches, as when the stub moves from v1 to v2, an engine or credential is added or removed, `approve` changes, a `pick` job or its `run-name:` comes or goes, or the review job or workflow is renamed, the facts form is the proposed change in Step 5, shown and written on the user's yes like any other config write. If the user still declines, the report lists each mismatch as a problem that will make the PR skills misread reviews (they would offer `oauth` or `api-key` to a v2 stub, wait for replies the workflow no longer sends, refuse an engine the stub now passes, or miss an approval), not as a note.

Either way, take every fact from the stub and the parts above, not from the old text. The old section's answers to *Resolved findings count as clean* and *Review rules* become those facts, and anything repository-specific it says that still applies stays as a line of its own (above), so a conversion drops nothing of the repository's own. When the interface can't be read (*The interface*, exit 2), the old section's engine defaults are the fallback for the defaults facts, ahead of the last known ones, and the report says they weren't checked against the workflow.

**When migrating,** the same rules apply. An old section that describes an older reviewer's signals, such as `@claude review` requests, a summary with a different heading, or a SHA in backticks, no longer matches the stub, so the facts form is the proposed change.

## Secrets and the app

Skip this part when there's no GitHub repository, and say so.

- **Check the names the stub needs:** run `bash <this skill's folder>/scripts/check-env.sh --review` again, with `--secret <name>` or `--variable <name>` for each of these. Where the stub's `secrets:` reads one of the secrets from another name, give that name instead.
  - the engine credential secrets the user chose, or, in the review workflow's own repository, the ones its local stub passes. At least one of the default reviewer's engine's two must be set, or every run fails; say so when neither is. Another engine with neither set fails only the requests that name it. Where the user chose both of an engine's credentials but only one is set, a review on the other fails: a `/review` line naming it gets a failure reply, and when that engine's default credential input names it, so does every review of that engine that names no credential, the automatic one included;
  - `--secret REVIEW_APP_PRIVATE_KEY` and `--variable REVIEW_APP_CLIENT_ID`, both required;
  - `--runner-variable RUNS_ON_LINUX`, or the name the stub's `runs-on` reads, only when the stub reads its runner from a variable. Give no command to set it: the runner hosts write it, so point the user at their runners' setup (for `it-works-on-local-dev`, the README of `it-works-on-local-dev/runners`).

  Report which are set and which are missing, naming each one that isn't set yet. For each missing one, give the user the command the script prints, to run themselves (`gh secret set <name>` prompts for the value), and point them at the pages of `it-works-on-local-dev/code-review`: `docs/CODEX_ENGINE.md` for the Codex secrets (its *Codex credentials* section, which stores `CODEX_AUTH_JSON` compacted), `docs/ANTIGRAVITY_ENGINE.md` for the Antigravity secrets (its *Antigravity credentials* section, which signs in inside a Linux container and stores `ANTIGRAVITY_AUTH_JSON` as one compact JSON object), and `docs/SETUP.md` for creating the review GitHub App (permissions Contents: Read-only, which a private repository needs, and Pull requests and Issues: Read and write), installing it on the repository, and setting the client-ID variable and the private-key secret. Never name a value, never set one yourself, and never ask for a value in the session.
- **The review GitHub App must be installed on the repository.** `gh`'s token can't check that reliably. If *Review facts* found the app's `<slug>[bot]` login in a recent PR comment here, it's installed; otherwise ask the user to check the app's installation in their GitHub settings, and that its repository access includes this repository. In a repository that isn't public (the visibility is anything but `PUBLIC`), also ask the user to confirm the app has Contents: Read-only, even when every secret is set: an app created before the README asked for it can lack it, and the review then can't fetch the base branch. If they add it to an existing app, the installation's owner has to accept the updated permissions in their GitHub settings before reviews get it.

## In the report

- the stub, written or left as it was, or that it doesn't apply in the review workflow's own repository;
- which version the stub calls: v2, a v1 stub moved to v2 with what changes for the repository's PRs, or a stub the user kept on v1 (`legacy-stubs.md` says what to add for those);
- when the interface couldn't be read, that the stub's inputs and the config's defaults weren't checked against the workflow, and which defaults came from the last known ones;
- the review secrets, the variable and the app, as *Secrets and the app* found them, and a stub the user kept on `secrets: inherit`;
- a long-form Review section the user kept, and, as a problem, each way it no longer matches the stub (*A section in the long form*).
