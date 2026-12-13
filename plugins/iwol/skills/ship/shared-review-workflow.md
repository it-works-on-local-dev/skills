# The shared review workflow's signals

Read this when the config's Review section is in the facts form, as *Where the signals come from* in `review-loop.md`, next to this file, tells the two forms apart; a full-form config is read as it is, and this file isn't needed. `review-loop.md` also says which section a step needs: an ordinary round needs none of it beyond *The facts*, since `review-status.sh` already sorts this workflow's signals.

This is the protocol of the shared review workflow in it-works-on-local-dev/code-review at v2, which runs each review with one of three engines, Claude, Codex or Antigravity, and which a repository calls from the stub `/iwol:setup` writes. Skip *With a picker job* unless the config's `Picker job:` fact names a job (anything but `no`), and *A stub on v1* unless its `Review workflow ref:` is on v1: `v1` itself, or another ref followed by what it pins when that's a 1.x release (such as a SHA or `v1.2.1` written as "pinning 1.2.1 (v1)"). In the protocol's own patterns, `<PR>`, `<sha>`, `<n>`, `<run-id>`, `<comment-id>`, `<requester>` and `<request time>` are part of the text, not facts.

## The facts

The config gives these, one line each. `/iwol:setup` reads them from the stub and from the workflow at the stub's ref. Some are absent by design, so a missing one of these isn't a reason to stop and ask for `/iwol:setup`: `Review workflow ref:` in the review workflow's own repository; `Default reviewer:`, `Codex defaults:` and `Antigravity defaults:` on v1; `Run names:` without a picker job. A missing `Reviewer:` login or `Picker job:` is.

| Fact | Written in the protocol as | Values, and where they come from |
| --- | --- | --- |
| `Reviewer:` | `<stub file>`, `<login>`, and `<job name>` and `<workflow name>` when it names them | The stub's file in `.github/workflows/`, and the bot's login: the stub's `review-app-slug` input, or, when the stub has no `review-app-slug`, the `<app>` of `<app>[bot]` read from the bot's comments in PR history. Never a placeholder. Only where the stub's review job isn't named `Reviewer` (`Claude` on v1), or its workflow isn't named `Code Review`, the line adds "Its job is named `<job name>`, in the workflow `<workflow name>`." |
| `Review workflow ref:` | `<ref>` | `v2`, or `v1` for a stub kept on v1: the ref the stub calls the workflow at. Another ref the stub was kept at, such as a SHA or a `v1.x.y` tag, is followed by what it pins, such as "pinning 1.2.1 (v1)"; a ref that pins a 1.x release counts as v1 here. Left out in the workflow's own repository, whose stub calls it by path. |
| `Default reviewer:` | `<default reviewer>` | `claude`, `codex` or `antigravity`: the stub's `default-reviewer`, else `claude`. v2 only. |
| `Claude defaults:` | `<Claude model>` at `<Claude effort>` on `<Claude credential>` | The stub's `default-claude-model`, else the workflow's own default at the stub's ref (for example `opus`); `default-claude-effort`, else the workflow's default (for example `xhigh`); `default-claude-credential` when it's `sub` or `api`, else the one `auto` takes. On v1: `default-model`, `default-effort` and `default-credential` (`oauth` or `api-key`), or no credential where the ref doesn't offer the choice. Or `can't be used here` when the stub passes neither Claude secret, as a stub whose engines are only Codex or Antigravity does. |
| `Codex defaults:` | `<Codex model>` at `<Codex effort>` on `<Codex credential>` | `default-codex-model`, else the workflow's own default at the stub's ref (for example a `gpt-` model); `default-codex-effort`, else the workflow's default; `default-codex-credential` when it's `sub` or `api`, else the one `auto` takes. Or `can't be used here` when the stub passes neither Codex secret. v2 only. |
| `Antigravity defaults:` | `<Antigravity model>` at `<Antigravity effort>` on `<Antigravity credential>` | `default-antigravity-model` without any effort on its end, else the workflow's own default at the stub's ref (for example a `gemini-` model); the effort on the end of `default-antigravity-model` when it has one, else `default-antigravity-effort`, else the workflow's default; `default-antigravity-credential` when it's `sub` or `api`, else the one `auto` takes. Or `can't be used here` when the stub passes neither Antigravity secret, or when the ref the stub was kept at doesn't declare Antigravity. v2 only. |
| `Secrets passed:` | `<secrets passed>` | The engine secrets the stub passes, e.g. `CLAUDE_CODE_OAUTH_TOKEN` and `OPENAI_API_KEY` (with `secrets: inherit`, the ones that are set). |
| `Approve:` | `<approve>` | `yes` when the stub passes `approve: true`, else `no`. |
| `Picker job:` | `<picker>` | `no`, or the picker job's name (`Runner` unless its `name:` says otherwise): a `pick` job that the review job needs, which only older stubs still have. |
| `Run names:` | `<run names>` | `yes` when the stub has the `run-name:` that names each comment's run after the comment, else `no`. Only with a picker job. |
| `Resolved findings count as clean:` | `<resolved findings clean>` | `yes` or `no`, as the user says. |
| `Review rules:` | `<review rules file>` | The file with the repository's own review rules, such as `AGENTS.md`, or `none`. |

## Reviewer

The workflow is called from `.github/workflows/<stub file>`, whose job is named `Reviewer`, and posts as `<login>[bot]` (GraphQL login `<login>`). Where the `Reviewer:` fact says "Its job is named `<job name>`, in the workflow `<workflow name>`", read `<job name>` in place of `Reviewer` (or of `Claude` on v1) at the start of every check name in this file, such as `<job name> / Claude` and `<job name> / request`, and `<workflow name>` in place of `Code Review` where GitHub's UI shows the workflow; `review-loop.md` says which `--checks` that calls for. "Reviewer" always means that stub job and the bot; the engine, Claude, Codex or Antigravity, is what runs a review, and shows only in the review check's name, the failure reply and the summary footer.

## Review workflow ref

The ref the stub calls the workflow at, `<ref>`: `v2` moves to each compatible 2.x release of `code-review.yml`; `v1` is frozen at 1.2.1, the last release of the workflow as `claude-code-review.yml`, with Claude as its only engine and the signals under *A stub on v1*.

## When it reviews

By itself when a PR opens ready or is marked ready (not drafts, fork PRs or PRs opened by bots); after that only on request, so every later push needs a request. If a reviewer reviews every push by itself, or can't be asked, the skills never request reviews.

## Requesting a review

Comment a line starting `/review` on the PR, optionally `/review [claude|codex|antigravity] [model] [effort] [sub|api]` in any order, each optional.

- A model implies its engine (`gpt-...` is Codex; `gemini-...` is Antigravity; `opus`, `sonnet`, `haiku`, `fable`, `best` and `claude-...` are Claude); with neither an engine nor a model, the engine is the stub's `default-reviewer`, `<default reviewer>` here.
- Defaults: Claude `<Claude model>` at `<Claude effort>` on `<Claude credential>`; Codex `<Codex model>` at `<Codex effort>` on `<Codex credential>`; Antigravity `<Antigravity model>` at `<Antigravity effort>` on `<Antigravity credential>`.
- `opus` is an alias for the newest Opus model the workflow's Claude Code knows; Codex and Antigravity have no aliases, so their models are concrete `gpt-` and `gemini-` names.
- A Gemini model with an effort on the end, as `agy models` lists it (such as `gemini-4-neon-high`), means that model at that effort, and a different effort word in the same request fails.
- Antigravity is experimental in the workflow, and each Gemini model has only some of the efforts: a review at one its model lacks fails, and the reply quotes agy's message naming the ones it has.
- An engine whose defaults fact says it can't be used here, because the stub passes neither of its secrets or the ref the stub was kept at doesn't declare it, has no defaults: a request naming it, or one of its models, gets a request-failure reply.
- Efforts are `low`, `medium`, `high`, `xhigh` and `max`, and Codex also takes `ultra`.
- `sub` and `api` name the engine's own credential: for Claude `CLAUDE_CODE_OAUTH_TOKEN` and `ANTHROPIC_API_KEY`, for Codex `CODEX_AUTH_JSON` and `OPENAI_API_KEY`, for Antigravity `ANTIGRAVITY_AUTH_JSON` and `GEMINI_API_KEY`; they apply to the engine the request names or implies, else to the `default-reviewer`'s.
- The stub passes `<secrets passed>`.
- A request that doesn't parse gets a bot reply starting "Review request failed:" and doesn't count: two engines or models, an engine that contradicts the model, `ultra` on a Claude or Antigravity review, a Gemini model with an effort on the end plus a different effort word, the old words `oauth` and `api-key` (the reply says they are now `sub` and `api`), an engine with neither of its secrets passed (the reply names both), or a credential the stub doesn't pass.
- An automatic review (a PR opened ready or marked ready) reads the last line starting `/review` in the PR description the same way, engine, model, effort and credential included, except that a description line that doesn't parse, or names an engine with no secret passed, just means all the defaults, and a credential it names that isn't passed is ignored and the engine's default used.

## In progress

A running `Reviewer / Claude` check for an automatic review, `Reviewer / Codex` or `Reviewer / Antigravity` for a Codex or Antigravity one (GitHub's UI shows it as `Code Review / Reviewer / Claude`; match on `Reviewer / Claude`, `Reviewer / Codex` or `Reviewer / Antigravity`), or a 👀 on the request comment for a requested one. The 👀 stays, so only a later summary, failure reply or withheld notice ends a round, or, with a picker job, what *With a picker job* says for a request that never got its 👀; only bot comments newer than the request count. An automatic review also leaves a 👀 on the PR description, which stays from the first review on, so it never marks a review in progress.

## Clean

A summary comment from the bot that starts with the heading `### No issues found! 🚀`, then, each after a blank line, the reviewer's short note, one line per check result from the workflow's checks job, and `Reviewed by Claude with ... effort` (`Reviewed by Codex with ... effort` or `Reviewed by Antigravity with ... effort` for those engines) followed by a last line `Reviewed head: <sha>` naming the PR's head by its full 40-character SHA, bare (no backticks).

Summaries from before the engine names have a `Reviewed with ... effort` footer instead, and older ones still, on PRs reviewed before the workflow changed, start with the plain line `No issues found.` (no heading and no note, and a `Requested ... effort` footer); all count as clean. A summary naming an older head, or saying the review was partial, isn't clean: the workflow adds a line starting `Partial review:` when the reviewer didn't cover every changed file, and an older summary says so in the reviewer's own words.

Approval, by the `Approve:` fact:

- **`yes`:** with the stub's `approve: true`, a clean review whose checks all passed, run while every review thread the bot started was resolved, also submits a GitHub approval on the reviewed head, and a later review that isn't clean dismisses it; the summary stays the clean signal, and a PR can count as clean with no formal GitHub approval: when it's clean only because its findings were resolved, since the review that raised them gave none and dismissed any earlier one, when its summary lists a check as unavailable, since the workflow approves only when every check passed, or when its review ran while a review thread the bot started was still unresolved, since that review gave none even if the thread is resolved afterwards.
- **`no`:** without `approve: true` in the stub, the reviewer never submits a GitHub approval.

## Findings

Inline comments from the bot, one per finding. The summary starts with an `### N issue(s) found` heading (`### 1 issue found`, `### 2 issues found`) in place of the clean heading, then lists each finding as one `- ` line; an older summary lists them with no heading, in place of "No issues found.". No priority badges; take priority from the wording. A summary line with no inline comment is still a finding.

## Counting review rounds

Count the bot's summary comments, the ones with a `Reviewed head: ` line. GitHub records an empty `COMMENTED` review per inline comment, so GitHub's review count overcounts.

## Resolved findings count as clean

`<resolved findings clean>`. Yes means a review on the head commit counts as clean once every thread from it has an outcome reply and is resolved, but never a review that requests changes or says it was partial. A repository says no if its reviewer always gives an explicit clean signal or approval.

## Usage limit and other failures

- The workflow has no usage-limit message of its own.
- A failed, timed-out or cancelled review gets a bot comment starting "Review didn't finish" for a requested review, or a red `Reviewer / Claude` (or `Reviewer / Codex` or `Reviewer / Antigravity`) check for an automatic one.
- When Claude's run itself ended in an error, such as a usage limit or "Credit balance is too low", which a retry won't fix, the comment goes on "Claude stopped with an error:" and quotes it, and the check carries it as a `Claude review failed` annotation (`gh run view <run-id>` lists it); without one, the comment says the review may have hit the 60-minute limit or a newer review replaced it.
- A red `Reviewer / Codex` or `Reviewer / Antigravity` check carries no such annotation, so its error is read from the run log (`gh run view <run-id> --log-failed`).
- A Codex review's reply says only that Codex's run failed and its error is in the run log (`gh run view <run-id> --log-failed`); one that ran on `sub` also says the stored login may have gone stale, which only logging in again and resetting `CODEX_AUTH_JSON` fixes.
- An Antigravity review's reply goes on "Antigravity stopped with an error:" and quotes agy's own error when agy stopped before the model ran (an effort the model lacks, a failed login, Docker missing on the review runner), and otherwise says Antigravity's run failed and its error is in the run log (`gh run view <run-id> --log-failed`), where an error after the model ran, such as a Gemini quota or billing error, shows up only there; one that ran on `sub` also says to sign in again and reset `ANTIGRAVITY_AUTH_JSON` if the stored login expired.
- Neither stale login is fixed by a retry.
- A red `Reviewer / request` check with a skipped review check also means the automatic review failed.
- A red `Reviewer / checks` stays out of it: the review still runs and reports the checks as unavailable.
- When the review's summary held a credential-shaped string (a JSON Web Token, an `sk-`, `ghp_`, `gho_`, `ghu_`, `ghs_`, `ghr_` or `github_pat_` key, or a Google `AIza` API key, `ya29.` access token or `1//` refresh token), the summary isn't posted and the bot comments a notice starting "Review output withheld:" with a run link and no `Reviewed head:` line; it ends the round and isn't clean. A requested review gets it in place of "Review didn't finish", an automatic one gets it plus a red `Reviewer / Claude` (or `Reviewer / Codex` or `Reviewer / Antigravity`) check.
- Each run, a failed one included, uploads the artifact `code-review-pr<PR>-<sha>-attempt<n>` with the check output, the diffs it read and an execution log (a Codex review's `codex-final-message.json` in its place, an Antigravity review's step log `antigravity-steps.jsonl`, listing each file it read and whether the read was refused), kept for 14 days, except when the summary was withheld or one of those files holds a credential-shaped string.
- Replies from before the engine names start "Claude review request failed:" or "Claude review didn't finish", and their artifacts are named `claude-review-pr<PR>-<sha>-attempt<n>`.
- Retry an automatic review with `gh run rerun <run-id>` (all jobs, so every job runs again, and a picker job picks the runner again if the stub has one); retry a requested one with a new `/review`.

## Review rules

Generic rules live in the workflow's prompt; repository-specific ones in `<review rules file>`, read from the base branch.

## With a picker job

Only when the `Picker job:` fact names a job: a `pick` job, named `<picker>` (`Runner` below), that the review job needs. Without one, none of this section applies, and a request that never gets its 👀 ends nothing by itself.

- A red `Runner / …` check (the `Reviewer / Claude` check then shows as skipped) means the automatic review failed too.
- A requested review whose `Runner / pick` fails gets no 👀, no reply and no red check on the PR: the called workflow never starts, and GitHub attaches checks from `issue_comment` runs to the default branch's head commit, not the PR's.
- What ends a round for a request that never got its 👀 depends on the `Run names:` fact: one of the two cases below applies.

### With run names (`Run names: yes`)

When a request has no 👀 after a few minutes, find the request's own run by its comment's id (the number after `#issuecomment-` in the URL `gh pr comment` prints), among the runs its requester started since the request: `gh run list --workflow <stub file> --event issue_comment --user <requester> --created ">=<request time>" --limit 100 --json databaseId,status,conclusion,displayTitle --jq '.[] | select(.displayTitle | endswith("(comment <comment-id>)"))'`, where `<requester>` is the login that posted the request and `<request time>` its `created_at`. (`review-status.sh --request-runs <stub file>` does this lookup.)

- Decide by its `status` first: anything but `completed` means keep waiting.
- A completed run that concluded `failure`, `cancelled` or `timed_out` means the request failed, so retry it once with a new `/review`; if the retried request's own run also ends without a 👀, stop and tell the user, with the links to both runs, since some failures (a broken picker, a wrong review app key) repeat on every request.
- Any other conclusion (`startup_failure`, where GitHub refused to start the run, for example because a ref the stub calls stopped declaring an input or secret it passes; `skipped`, where the comment didn't pass the picker's filter; or `success` with still no 👀 or summary), or no matching run after a few minutes, would end the same way again: stop and tell the user, with the run's link, instead of posting another `/review`.
- Only that run counts: runs for other PRs' comments, or for a comment that only mentions `/review` in prose, fail too.

### Without run names (`Run names: no`)

No run can be tied to its comment, so when a request still has no 👀 after a few minutes, stop and tell the user, with the request comment's link, instead of posting another `/review`. (`review-status.sh --picker` reports this as `no-sign`.)

## A stub on v1

Only when the `Review workflow ref:` fact is on v1: `v1`, or another ref that pins a 1.x release, such as one written "pinning 1.2.1 (v1)". That's a repository whose stub still calls `claude-code-review.yml@v1`, or that workflow at a 1.x SHA or tag (usually from `.github/workflows/claude-code-review.yml`, with its job named `Claude` unless the `Reviewer:` fact names another). The sections above apply with these changes, since v1 has Claude as its only engine and the older names:

- **Reviewer:** the stub's job is `Claude` (or the `<job name>` the `Reviewer:` fact gives); the sentence about the engine doesn't apply.
- **Requesting a review:** `/review [model] [effort] [oauth|api-key]` in any order, with no engine word; defaults from the stub's `default-model`, `default-effort` and `default-credential` (`oauth` or `api-key`), which the `Claude defaults:` fact gives; `oauth` runs the review on `CLAUDE_CODE_OAUTH_TOKEN` and `api-key` on `ANTHROPIC_API_KEY`; a request that doesn't parse, or names a credential the stub doesn't pass, gets a reply starting "Claude review request failed:". These don't apply: the sentence saying a model implies its engine, the Codex and Antigravity defaults and secrets, the clause saying Codex and Antigravity have no aliases, the sentences about Gemini models, `ultra`, the sentence about what `sub` and `api` name, and the sentence listing what fails to parse. The PR description sentence becomes: An automatic review (a PR opened ready or marked ready) reads the last line starting `/review` in the PR description the same way, model, effort and credential included, except that a description line that doesn't parse just means all the defaults, and a credential it names that the stub doesn't pass is ignored and the default used. Where the workflow at the stub's ref doesn't offer the credential choice (no `default-credential` input, as in an older 1.x release, and no credential in the `Claude defaults:` fact), `[oauth|api-key]` and the default credential don't apply either, and that sentence reads `model and effort included` and ends at `all the defaults`.
- **In progress**, **Usage limit** and every other section: the checks are `Claude / review`, `Claude / request` and `Claude / checks` (GitHub's UI shows `Code Review / Claude / review`) in place of `Reviewer / Claude`, `Reviewer / Codex` or `Reviewer / Antigravity`, `Reviewer / request` and `Reviewer / checks`, and a round ends on a summary or failure reply, with no withheld notice.
- **Clean:** the footer is `Reviewed with ... effort`, and older summaries are as above.
- **Usage limit:** a failed requested review's reply starts "Claude review didn't finish". The Codex and Antigravity sentences, the "Review output withheld:" sentences (v1 posts no such notice) and the sentence about replies from before the engine names don't apply; the artifact is `claude-review-pr<PR>-<sha>-attempt<n>`, with the execution log, the check output and the diffs it read.
