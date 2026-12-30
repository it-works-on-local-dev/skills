# Older review stubs

Read this from `review-workflow.md` when the existing stub, or in the review workflow's own repository its local stub, calls `claude-code-review.yml` (v1) or has a `pick` job. It covers moving a v1 stub to v2, a stub the user keeps on v1, and a stub that still picks its runner with a `pick` job.

## A stub on v1

v1 is frozen at 1.2.1, the last release of the workflow as `claude-code-review.yml`, with Claude as its only engine, and keeps working for a stub the user keeps on v1. The workflow's `main` renamed that file to `code-review.yml`, so a stub calling `claude-code-review.yml@main` fails at startup on every PR, with GitHub's "This run likely failed because of a workflow file issue".

### Moving it to v2

Propose moving a v1 stub to v2, the recommended version, and ask; `@v1` keeps working, so the user may keep it. Moving means `git mv .github/workflows/claude-code-review.yml .github/workflows/code-review.yml` when the stub has that name; the path `it-works-on-local-dev/code-review/.github/workflows/code-review.yml@v2`; the `review` job's `name: Reviewer` in place of `Claude`; `default-model`, `default-effort` and `default-credential` renamed `default-claude-model`, `default-claude-effort` and `default-claude-credential`, with `oauth` and `api-key` becoming `sub` and `api`; the `issue_comment` comment as in the v2 stub; and the *Engines* question, with Claude as the proposed answer. The config's Review section moves with it: its facts become v2's, as `review-workflow.md`'s *The Review section* gives them, and a long-form section, whose lines describe v1's signals, no longer matches a v2 stub, so the facts form is the proposed change with the move, as *A section in the long form* there says. Say what changes for the repository's PRs: the review check becomes `Reviewer / Claude`, so a branch protection rule or ruleset that requires `Claude / review` has to drop it (nothing should require the engine-named check), and `/review` lines take `sub` and `api` and refuse `oauth` and `api-key`. From there the stub is a v2 stub, and `review-workflow.md` applies as it stands.

### The ref of a v1 stub

- **At `main`, or at another ref where `claude-code-review.yml` is gone** (`review-interface.sh <ref> claude-code-review.yml` exits 3): it can't run, so propose moving it to v2 (above), or, if the user keeps v1, `v1` in its place, saying why.
- **At any other ref**, such as `v1` or a commit SHA pinning a 1.x release, that the user keeps on v1: keep it. If it's not `v1`, show it and ask whether to keep it.

### Keeping it on v1

If the user keeps v1, compare the stub with the v1 stub instead, including the credential words in its `issue_comment` comment (below), and propose nothing about engines. The parts of `review-workflow.md` apply with these differences:

- **Names:** where `review-workflow.md` names the job `Reviewer` and its check `Reviewer / Claude`, a v1 stub has `Claude` and `Claude / review` (its checks are listed under *The stub* below); the `Reviewer:` fact names another job only where the stub keeps one.
- **The interface:** `bash <this skill's folder>/scripts/review-interface.sh <ref> claude-code-review.yml`. It's v2's, except that Claude is the only engine, so there's no `default-reviewer`, no Codex or Antigravity input and no Codex or Antigravity secret, and the Claude inputs are `default-model`, `default-effort` and `default-credential` (`auto`, `oauth` or `api-key`, and only in releases that offer the credential choice, below).
- **The credential choice** (every v2 release offers it): the interface shows whether the workflow at the stub's ref declares the `default-credential` input (1.2.1, which `v1` names, does). A workflow that declares it lets a `/review` line name `oauth` or `api-key`, and hands the review only the credential it runs on; a stub that passes `default-credential` to an older one stops every review, since GitHub won't start a workflow passed an input it doesn't declare. In the review workflow's own repository, the local workflow file decides whether the choice is offered (`review-interface.sh --local <its path>`).
  - Read, without `default-credential`: the choice isn't offered. Write no `default-credential`, ask no default below, leave the credential words out of the stub's `issue_comment` comment, and write the config's `Claude defaults:` with no credential. Say so in the report, and that running `/iwol:setup` again once the workflow at that ref declares the input adds them.
  - Exit 2 or 3: the lookup failed, for example a refused call or a ref that doesn't exist, which tells you nothing about the input. Say so and ask the user whether the workflow at that ref declares `default-credential`. Until they answer, keep an existing stub's `default-credential`, the credential words in its `issue_comment` comment, and the config's `Claude defaults:` credential (or, in a long-form section, its credential wording) as they are, and propose neither adding nor removing them.
- **Claude credentials:** asked always, since Claude is the only engine. The question's words for a `/review` line are `oauth` and `api-key`; where the credential choice isn't offered, it says instead that with both every review runs on the API key, and no default is asked. The default, where it's asked, is `default-credential: oauth` or `api-key` under `with:`. On v1 propose removing a `default-credential` where the interface lacks the input.
- **`secrets:`:** only the Claude credential lines; a block that leaves out both Claude credentials can't run.
- **Default models and efforts:** `default-model` and `default-effort`.
- **The stub** keeps its file, usually `.github/workflows/claude-code-review.yml`, and differs from *The stub template* in:
  - `uses: it-works-on-local-dev/code-review/.github/workflows/claude-code-review.yml@v1`;
  - the `review` job's `name: Claude`, so its checks read `Code Review / Claude / review`, `/ request` and `/ checks`, and the comment above the job says so;
  - the `issue_comment` comment's request line, `/review [model] [effort] [<credential words>]`, ending at `[effort]` where the workflow at the ref doesn't offer the credential choice. As on v2 (*Engines* in `review-workflow.md`), the credential words name only what the stub passes, since a request naming a credential it doesn't pass gets a failure reply: `oauth` when it passes `CLAUDE_CODE_OAUTH_TOKEN` and `api-key` when it passes `ANTHROPIC_API_KEY`, in that order, joined with `|`, in brackets, as in `[oauth|api-key]` or `[oauth]` (under `secrets: inherit`, the ones the name lists show set). On a re-check where the workflow at the ref offers the credential choice, a comment that lists a credential the stub doesn't pass, or leaves out one it does, is a difference to propose; where it doesn't, any credential words in the comment are the difference; and while the lookup is unanswered (exit 2 or 3, above), the words stay as they are;
  - only the Claude credential lines, and no `default-reviewer`, Codex or Antigravity input;
  - `default-credential: <oauth or api-key>` in place of `default-claude-credential`, and `default-model` and `default-effort` in place of the other `default-claude-*` inputs.
- **The Review section:** the facts as `review-workflow.md` gives them, with:
  - `Review workflow ref:` `v1`, or the 1.x ref the user kept, followed by what it pins, worked out as *The ref* in `review-workflow.md` says, such as "pinning 1.2.1 (v1)";
  - no `Default reviewer:`, `Codex defaults:` or `Antigravity defaults:` line;
  - `Claude defaults:`: the model and effort, the workflow's own unless the stub sets `default-model` or `default-effort`, then, where the workflow at the stub's ref offers the credential choice, the default credential, `oauth` or `api-key`: the stub's `default-credential`, or else the one Claude credential it passes (with both passed, `auto` or no `default-credential` means `api-key`). Where it doesn't offer the choice, no credential;
  - `Secrets passed:` the Claude credential secrets the stub passes (with `secrets: inherit`, the ones that are set).
- **Secrets and the app:** the engine's default credential input is `default-credential`.
- **In the report:** that the stub is kept on v1, and, when the workflow at the stub's ref doesn't offer the credential choice yet, that the stub and config leave it out until a re-check.

## A stub with a `pick` job

A stub written earlier may still have the shape this skill used to write for self-hosted runners: a `pick` job named `Runner` that calls a reusable runner-picker workflow with `RUNNER_STATUS_TOKEN` as its only secret, a `review` job with `needs: pick` and `runs-on: ${{ needs.pick.outputs.linux }}` (the latest such stubs put the Dependabot check in `self-hosted-runners.md` in front of it), and a `run-name:` that names each comment's run `Code Review (comment <id>)`. A hosted job is billed a whole minute however short, so that `pick` job costs a billed minute every time a review might follow.

When the user turns self-hosted runners off, `review-workflow.md`'s *Self-hosted runners* item removes the `pick` job. For one with a `pick` job whose user keeps self-hosted runners on, propose the variable in its place when the repository has it (the name lists show `RUNS_ON_LINUX`, or the name the user gives): remove the `pick` job and the `review` job's `needs: pick`, and pass the variable as `runs-on`, as `self-hosted-runners.md` says. The `run-name:` can stay, since it only titles runs. Where the repository has no such variable, or the user declines, keep the picker block as it is, also when the stub moves from v1 to v2, except for its `if:` and the `review` job's `runs-on`, which carries the same Dependabot check as the variable does, so propose `runs-on: ${{ github.event.issue.user.login == 'dependabot[bot]' && '"ubuntu-latest"' || needs.pick.outputs.linux }}` where it's missing; the config's `Picker job:` fact then names it (below).

A kept `pick` job's `if:` is compared, in substance, with the review workflow's `request` job's filter, which the picker copies so that it starts only when a review might follow, and a difference is proposed. The filter is: on `pull_request` events, a non-draft PR whose head is in the repository itself and whose author isn't a bot; on `issue_comment` events, a comment on a PR (not a plain issue) from an owner, member or collaborator whose body contains `/review`, or `@<slug>` when the stub passes `review-app-slug`:

```yaml
    if: >-
      (github.event_name == 'pull_request' &&
        github.event.pull_request.draft == false &&
        github.event.pull_request.head.repo.full_name == github.repository &&
        github.event.pull_request.user.type != 'Bot') ||
      (github.event_name == 'issue_comment' &&
        github.event.issue.pull_request &&
        (contains(github.event.comment.body, '/review')
          || contains(github.event.comment.body, '@<slug>')
        ) &&
        contains(fromJSON('["OWNER", "MEMBER", "COLLABORATOR"]'), github.event.comment.author_association))
```

A `pick` job still on the filter this skill once wrote, `github.event_name == 'pull_request' || github.event.issue.pull_request`, is one such difference: it spends a billed runner minute on every PR event and every comment on a PR, the bot's own summary comments included, so a re-check proposes the filter above in its place. The `|| contains(github.event.comment.body, '@<slug>')` line is there exactly when the *Mentions* answer has the stub pass `review-app-slug`, with the slug it passes (written literally: a caller can't read the workflow's `inputs`), and absent otherwise, so add, change or remove that one line to match, leaving the `) &&` line after it: without the mention line the group reads `(contains(github.event.comment.body, '/review')` on one line and `) &&` on the next. Without it, a thank-you mention skips `pick`, and `review` with it, so the mention never gets its 🎉; with it and no `review-app-slug`, `pick` is billed for comments the workflow ignores. The filter must change when the workflow's request filter changes. The current one is the `if:` of the `request` job in the workflow file the stub will call once saved, in `it-works-on-local-dev/code-review` at the ref it will call it at (*The ref* in `review-workflow.md`, or *The ref of a v1 stub* above): the filter that `docs/SELF_HOSTED_RUNNERS.md` on that repository's `main` says such a picker copies. `review-interface.sh` doesn't print job filters; read the file with `gh api -H 'Accept: application/vnd.github.raw' 'repos/it-works-on-local-dev/code-review/contents/.github/workflows/<file>?ref=<ref>'`.

**The Review section,** with a picker job: write `Picker job:` with the picker job's name as GitHub shows it: its `name:`, `Runner` in the stubs this skill wrote, or its job ID, `pick`, when it has none; and `Run names:` `yes` only when the stub as it will be saved also has the `run-name:` that names each comment's run, otherwise `no`, since the lookup by comment id would match a run name the stub never sets. A picker stub without it is, for example, one written before the `run-name:` existed that has kept its picker since, or the local stub in the review workflow's own repository, which this skill doesn't write.

**Secrets and the app,** with a picker job: also check `--secret RUNNER_STATUS_TOKEN`, required for the picker to pick; without it the picker falls back to GitHub-hosted runners.
