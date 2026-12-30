# The review loop's shared parts

Read this when a PR has a reviewer (the config's Review section doesn't say `Reviewer: none`) and you're about to read its review, request one, or answer its threads. `/iwol:ship` and `/iwol:beads-ship` both follow it, and "the PR" is whichever PR the calling skill is working on.

An ordinary round needs the sections up to *Replying and resolving*, except two: read *Review options* only when the user asks for a review engine, model, effort or credential, and *A PR that changes the review workflow* only when the PR changes it. The sections from *When a review fails* on cover rare paths: read each only when its heading's condition holds. `<ship>` below is the folder this file is in (`../ship` from beads-ship's folder), and the scripts are in `<ship>/scripts/`.

## Where the signals come from

The config's Review section describes the reviewer in one of two forms. Tell them apart once, at the start of the loop:

- **The facts form:** the section has no `Clean:` line, and its `Reviewer:` line says "the shared review workflow". Its other lines are that workflow's facts, such as `Review workflow ref:`, `Default reviewer:`, `Picker job:` and `Run names:`; a repository may add lines of its own to them, which don't make it the full form. The signals are then in `shared-review-workflow.md`, next to this file. Read its *The facts* now, and read its other sections when a step below names one, with the facts filled in.
- **The full form:** any other Review section: one with its own `Clean:` line, with `In progress:`, `Requesting a review:`, `Usage limit:` and the rest. A config for any reviewer other than the shared review workflow has it, and so does any config written before the facts form existed. Its lines are the signals: use them as they are.

Below, "the `Usage limit:` signal" (or any other label) means the config's line in the full form, or, in the facts form, the section of that name in `shared-review-workflow.md`: *Usage limit and other failures* for `Usage limit:`, and *With a picker job* for what ends a round when a request never gets its 👀 and when a request's own run counts as failed. Quoted wording below is the shared review workflow's, on v2 unless it says v1, where v1 also means a ref that pins a 1.x release (*A stub on v1* in `shared-review-workflow.md`); for another reviewer, go by its own lines.

**Which way to read the round.** For the shared review workflow, in either form, run `review-status.sh` as it is: it sorts that workflow's signals itself. For any other reviewer, run it with `--raw`: it lists the bot's activity without sorting it, and you sort it by the config's lines.

## The reviewer's values

- `<bot>`: the REST login from the `Reviewer:` line, of the form `<app>[bot]`, e.g. `my-review-app[bot]` (in the facts form, `<login>[bot]`).
- `<summary marker>`: what starts the line that identifies a summary comment, from the `Clean:` and `Counting review rounds:` signals. For the shared review workflow it's `Reviewed head: `, followed by the SHA of the commit the review started from.
- `<review workflow>` and `<stub file>`: the workflow file the `Reviewer:` line names, `.github/workflows/<stub file>`, as `gh run list --workflow` takes it (such as `code-review.yml`).
- The in-progress signal, the request-failure reply, the didn't-finish reply, the withheld notice and the failed checks: what the `In progress:`, `Requesting a review:` and `Usage limit:` signals describe.

Only the reviewer the config names takes part. Don't wait for, request, or reply to any other review bot that still posts on the PR.

## Reading the review's state

A round starts when the PR opens ready, is marked ready, gets a request comment, or ends a draft toggle (*A PR that changes the review workflow*). Note that moment as the round's start with `date -u +%Y-%m-%dT%H:%M:%SZ`: that's GitHub's own format, and the times are compared as text, so any other format matches the wrong comments. For a request, also note the comment's id, the number after `#issuecomment-` in the URL `gh pr comment` prints. A skill that reads once, and so didn't note it, takes the latest request comment's `created_at`, or, for an automatic review, when the PR opened or was marked ready (for a reviewer that reviews every push by itself, when the head was pushed), so a signal from an earlier round never ends this one.

Then read the round:

```
bash <ship>/scripts/review-status.sh --bot '<bot>' --since <round start> [--request <comment id>] <PR>
```

Add what the reviewer calls for:

- `--picker` when the stub has a picker job: in the facts form, `Picker job:` names one; in the full form, the `In progress:` line keeps its clause about a request that never got its 👀. Pass `--request-runs <stub file>` in its place when the request's own run can be found by its comment's id: `Run names: yes`, or a `Usage limit:` line that shows that lookup.
- `--checks '<regex>'` when the review's checks aren't named the default way, so the script still sees them fail. The default knows a review job named `Reviewer` (v2) or `Claude` (v1) and a picker job named `Runner`. Where the `Reviewer:` line says "Its job is named `<job name>`, in the workflow `<workflow name>`" (in the full form, where its check names start with another job's name), or the picker job has another name, pass `--checks '^(<job name> / (Claude|Codex|Antigravity|request)|<picker> / .+)$'` on v2, or `--checks '^(<job name> / (review|request)|<picker> / .+)$'` on v1, with `Reviewer` or `Claude` for a job that kept its name and `Runner` for a picker that did. Leave the picker part out without a picker job.
- `--no-sign-after <n>`: how many minutes a request may go without its 👀 before `--picker` ends the round (default 5, the signals' "a few minutes").
- `--marker '<summary marker>'` when the config's marker isn't `Reviewed head: `.
- `--wait` to poll until the round ends. A review takes 5–10 minutes: the script polls every 30 s for the round's first 6 minutes, then every 90 s, and gives up `--timeout` minutes after the round started (default 20). Start it in the background (`run_in_background`) and act when it exits.
- `--bodies` to print each comment's full text after its line: the summary, the quoted error, the run link. To read one comment instead: `gh api repos/{owner}/{repo}/issues/comments/<comment id> --jq .body`.
- **Another reviewer:** `--raw`, with `--checks '<regex>'` naming that reviewer's checks if it has any, and `--marker` if its summaries have a marker line. It prints the bot's PR comments, inline comments and reviews since the round's start, with their text; its reactions on the PR and on the request; and the head's checks. Its `round` is `activity` once the bot did something after the round's start: sort what it listed by the config's lines. If that activity doesn't end the round, such as a note that the review started, wait again with `--newer-than <its time>`, so only later activity ends the wait.

It reads the PR's head, the bot's issue comments and inline comments, the review's checks on the head and, with `--request`, the request's 👀. What it applies, so you don't have to:

- Only bot activity created after the round started counts: the summary, the failure notices, the inline comments and failed review checks. Earlier rounds' comments stay on the PR, and a re-request on an unchanged head (after a partial or failed review) would otherwise find the old summary or notice at once and end the round.
- It reads every page. Our own replies count as review comments, so a few rounds can push the reviewer's newest activity past the first page of 30. `gh api --paginate` applies `--jq` to each page separately, which is why a hand-written read must filter with `select` and never compute a `length` or `last` across pages inside `--jq`.
- It finds a summary by its marker line, never by its heading, and compares the SHA there with the PR's `headRefOid`. It reads the full SHA after the marker whether or not it's in backticks, or a shorter one the head starts with.
- An automatic or toggle-triggered review shows the pending check the `In progress:` signal names (`Reviewer / Claude`, `Reviewer / Codex` or `Reviewer / Antigravity`), and a requested review gets a 👀 on the request comment. The 👀 marks the start and stays after the review ends, so only a summary, a failure notice or a withheld notice ends the round, or, for a request that still has no 👀 after a few minutes, what the `In progress:` and `Usage limit:` signals say about it (in the facts form, *With a picker job*). A review started by opening, marking ready or toggling posts no failure notice; a red check is its only sign.
- **A request with no 👀 and no picker job** ends nothing by itself, so it stays `pending`. A skill that waits keeps waiting until the timeout. A skill that reads once stops after 5 minutes and tells the user, with the request comment's link, and posts no further request on that PR until they say.

**If the script exits with an error** instead of a `round` line, its message says which read failed. Without `--wait`, any failed read stops it; with `--wait`, it retries a failed read on the next pass and stops after three failed passes in a row. Run it again once; if it fails again, tell the user, with its message.

Its last line, `round`, says where the round stands. Every value has a place to go:

- **`summary on-head clean`**, **`summary on-head findings`** or **`summary on-head partial`:** the round is over for the head. Read *What a summary says*, then do what the calling skill says for that kind.
- **`summary on-head unknown`:** a summary whose first line the script doesn't recognise, such as an older summary that starts with the plain line `No issues found.`: only its own words say whether the review was partial. Read it (`--bodies`) against the `Clean:` and `Findings:` signals, and go on as for the kind it turns out to be.
- **`summary unknown-head <kind>`:** a summary whose marker line names no SHA the script can read. Read it (`--bodies`); if the SHA it names is the PR's head, go on as for `summary on-head <kind>`; otherwise, or if it names none, request a re-review.
- **`summary older-head`:** the PR was pushed while the review ran. The round is over but doesn't cover the new head: request a re-review.
- **`activity`** (with `--raw`): sort what the bot did by the config's lines, as above.
- **`pending`:** still reviewing. Wait (`--wait`), or, for a skill that reads once, leave the PR for its next run.
- **`closed <state>`:** the PR was merged or closed with no signal from this round. The round is moot: stop the loop, and tell the user if it wasn't you who merged or closed it.
- **`timeout`**, **`request-failed`**, **`withheld`**, **`didnt-finish`**, **`check-failed <name>`**, **`request-run-failed <conclusion>`**, **`request-run-stop <conclusion>`** or **`no-sign`:** the round ended without a summary. Read *When a review fails*.

## What a summary says

Each round ends with one summary comment, shaped as the `Clean:` and `Findings:` signals describe: for the shared review workflow, a heading, the reviewer's note, a line per check, an engine footer, and a last `<summary marker>` line naming the commit the review started from by its full SHA. That last line is what identifies a summary, never the heading.

- **Clean:** no findings, unless it also says the review was partial.
- **Partial:** a changed file the reviewer couldn't inspect. For the shared review workflow, a line starting `Partial review:`; an older summary says it in the reviewer's own words, which the script can't see, so it reads an older summary as `unknown` for you to read. It isn't clean, even with no findings. Answer its findings as usual. A fix pushed in between brings its own request. When nothing is pushed, the calling skill says whether to request another review on the unchanged head: `/iwol:ship` does when the summary listed no findings, and `/iwol:beads-ship` once every thread from that summary has its outcome reply and is resolved. Either way the calling skill's round limit applies.
- **Findings:** each one is an inline comment from the bot created since the round started (the script's `finding` lines give their ids, and `--bodies` their text). A summary line with no inline comment is still a finding: answer it in a PR comment (*Outcome replies*).

**Counting rounds.** The script's `rounds` line counts the PR's summaries the way the `Counting review rounds:` signal says: the bot's comments with a summary marker line, from every round. Partial reviews count, which errs toward stopping early; failure notices don't match. Never use GitHub's own review count: it records an empty review for every inline comment, so it runs high. A PR's "<n>th summary" in the calling skill means its <n>th round counted this way.

## Requesting a review

The `When it reviews:` signal says when the reviewer reviews by itself: for the shared review workflow, when a PR into `main` opens ready or a draft is marked ready (not drafts, fork PRs or PRs opened by bots). It doesn't review later pushes on its own, so each one needs a request. If the config says the reviewer reviews every push by itself, or can't be asked, never request a review: wait for its next review of the new head instead.

Request it the way the `Requesting a review:` signal says; for the shared review workflow, a comment:

```
gh pr comment <PR> --body-file - <<'EOF'
/review
EOF
```

Pass the comment through `--body-file -`, never as `--body "/review"`: in Git Bash on Windows, an argument that starts with `/` is rewritten into a Windows path before `gh` sees it, so the comment posted reads `C:/Program Files/Git/review`. The workflow doesn't take that for a request, nothing says so, and the round then waits out its timeout. Text on standard input isn't rewritten. The same goes for a request with options (*Review options*): put the whole line in the heredoc.

Note the round's start and the comment's id as soon as it's posted (*Reading the review's state*). On a PR that changes the review workflow, don't post it; toggle instead (*A PR that changes the review workflow*).

### Review options

**The parameter.** `/iwol:ship`, `/iwol:beads-ship` and `/iwol:beads-run` take these options as an optional parameter, in the same words a `/review` line does: `antigravity`, `codex high` or `fable max`. Given that way, or asked for in words ("use Antigravity for the reviews"), they're the user's request for every review the run asks for, the first one included, until the user names others. Without them, every review uses the reviewer's defaults. Each skill says where its args may hold them.

The line takes the options the `Requesting a review:` signal lists, in any order: for the shared review workflow, `/review [claude|codex|antigravity] [model] [effort] [sub|api]` on v2, or `/review [model] [effort] [oauth|api-key]` on v1. Add an engine, model, effort or credential only when the user asks for one, e.g. `/review fable max`, `/review codex` or `/review api` (`/review api-key` on v1); otherwise add nothing to a request or a description. That signal says what can be picked (in the facts form, with the engine defaults and `Secrets passed:` facts), so name only what it offers:

- an engine word only one it lists (`claude|codex|antigravity` on v2 now; a config written before Antigravity lists `claude|codex`);
- where it lists engines, an engine named or implied by a model (`gpt-…` is Codex, `gemini-…` is Antigravity) only where the stub passes one of that engine's secrets (in the facts form, where that engine's defaults fact doesn't say `can't be used here`, which also covers a ref the stub was kept at that doesn't declare the engine);
- a credential only in the words it lists, `sub|api` or `oauth|api-key`, translating the user's word to that form (v2 refuses `oauth` and `api-key`, and v1 doesn't know `sub` and `api`), and only one the stub passes.

Anything else: leave it out and tell the user it can't be picked.

A review the reviewer starts by itself (a PR opened ready, a draft marked ready, a toggle) reads the PR description's last line starting `/review` the same way, with the defaults when there is none. So when the user asks for options for such a review, put `/review <what they asked for>` on its own line in the description, just before the attribution line: when opening the PR, or, before a toggle or before marking a draft ready, with `gh pr edit <PR> --body-file -` and the whole body in a quoted heredoc (`<<'EOF'`). Editing the body starts no review. A description line that doesn't parse, or names an engine with no secret passed, falls back to all the defaults, and a credential the stub doesn't pass is ignored and the default used, so hold it to the rules above. The line applies to every later toggle too, so once that round's summary arrives, put it back as it was unless the user wants it kept, as they do when the options came as the parameter.

### A PR that changes the review workflow

When the PR changes `<review workflow>`, or a workflow that file calls by local path (`./.github/workflows/…`), don't post a request comment. GitHub runs comment-triggered workflows from `main`, so the review would use `main`'s workflow and never exercise the PR's. Toggle the PR to draft and back instead: `ready_for_review` runs the PR's own workflow. GitHub runs no `pull_request` workflows on a PR that conflicts with its base, so check `gh pr view <PR> --json mergeable --jq .mergeable` first:

- **`MERGEABLE`:** toggle, each as its own command. The round starts at the second; read it as an automatic review, with no `--request`.

  ```
  gh pr ready <PR> --undo
  gh pr ready <PR>
  ```

- **`CONFLICTING`:** the toggle would start nothing. `main` has to be merged into the branch first, and that's a push: `/iwol:ship` tells the user and waits for their go-ahead, and `/iwol:beads-ship` does its *Sync with main* first.
- **`UNKNOWN`:** GitHub computes it lazily after a push. Check again after a few seconds.

The PR ends ready, as it was, so this isn't marking a draft ready. Options come from the description's last `/review` line (*Review options*). A skill that reads once counts the PR's latest `ready_for_review` event as its request (`gh api --paginate repos/{owner}/{repo}/issues/<PR>/events --jq '.[] | select(.event == "ready_for_review") | .created_at'`), and reads the review's progress and failures as for an automatic review.

## Outcome replies

Every finding in a review thread gets one reply in that thread that states its outcome, and then the thread is resolved with the reason that matches. Never resolve a thread without a reply, never leave a replied-to thread unresolved, and never answer thread findings with one combined PR comment in place of their threads. A thread resolved by hand without a reply still gets one: ask the user the outcome if it isn't clear. It keeps its resolution as set, since the skills never unresolve a thread: with the stub's `approve: true`, a review that runs while a thread the bot started is unresolved gives no approval, and GitHub reports no resolution reason to check against anyway.

- **Fixed:** `Fixed in <sha>: <what changed and why>`, resolved `ADDRESSED`. Post it only once the fix is pushed to that PR, never before. A fix that failed verification gets no reply yet, and its thread stays open.
- **Deferred:** `Deferred to <where>: <why it's left for later>`, resolved `WONT_FIX`. The calling skill says what `<where>` is and when a finding can be deferred: for `/iwol:ship`, an issue or a PR when there is one, otherwise "a follow-up"; for `/iwol:beads-ship`, the bead it goes to.
- **Declined:** `Not changing this: <reason>`, such as "already handled by X", "not applicable because Y", or "keeping the convention in <the file the `Review rules:` signal names>", citing the owner's decision or the review rule where one applies. Resolve it `WONT_FIX` when it's a valid point deliberately not acted on (out of scope, an accepted trade-off, an unlikely edge case, a choice the review rules say is intentional), and `INVALID` (shown as "Not an Issue") when it doesn't apply or is already handled.

Never resolve a thread `ADDRESSED` when nothing changed. End every reply with the footer `_🤖 Addressed by [Claude Code](https://claude.com/claude-code)_` on a line of its own. Replies are posted from the user's own account, so the footer is how a later run, `/iwol:beads-ship` and the desktop app's Auto-fix tell an outcome reply from other comments.

**A finding with no thread** can't be resolved, so it gets a footer-signed PR comment that links the item and states its outcome in the same words (Fixed, Deferred, Declined). Write it to a file outside the working tree and post it with `gh pr comment <PR> --body-file <file>`. An item counts as answered once a later footer-signed comment links to it. The two skills differ:

- `/iwol:ship` answers a summary line that has no inline comment in a PR comment of its own.
- `/iwol:beads-ship` answers a PR's feedback outside threads (review bodies and PR conversation comments that raise a problem) in one PR comment that links each item and states each one's outcome.

**Repeats.** A finding that repeats one already decided on the same PR, where the code shows nothing new, gets a reply that links the earlier decision (its outcome reply). A repeat of a Deferred or Declined decision gets that decision's reply and reason. A repeat of a Fixed decision gets `Not changing this: already fixed in <sha> (<link>)`, resolved `INVALID`: nothing changed for it this time, so it's never `ADDRESSED`.

## Replying and resolving

For each thread, write the reply to a file outside the working tree (`mktemp` prints a path; use the path it printed), then run, one call per thread (independent calls can go out together):

```
bash <ship>/scripts/reply-and-resolve.sh --reason <ADDRESSED|WONT_FIX|INVALID> --body-file <file> <PR> <comment id>
```

`<comment id>` is the finding's comment id. The script:

- finds the thread that holds it;
- refuses a reply whose first words don't match the reason (as above), or a body file inside the working tree;
- adds the footer when it's missing, and posts the reply with the body read from the file;
- resolves the thread with the reason, and reads it back.

A thread whose last comment is already a footer-signed reply gets no new reply, so a re-run after a failure is safe; a thread that was answered and then re-opened gets the new reply. A thread that's already resolved when it gets its reply, whether by hand or before it was re-decided, keeps its resolution as set, and the script says so: it never unresolves a thread (*Outcome replies* says why). `--dry-run` does the reads and checks and prints what it would post and run, changing nothing.

Why it works this way: a body passed inline (`-f body="..."`) breaks on newlines, backticks and code fences, and a file left in the working tree shows up as a change and stops the clean-up from removing a worktree. Don't post a reply by hand: the route needs the PR number (`pulls/comments/<id>/replies` doesn't exist and returns a bare 404, even for a valid id), and it's POST-only, so a plain GET returns 404 too; to check that a comment exists, use `pulls/<PR>/comments`.

## When a review fails

Read this when `review-status.sh` ends a round with `timeout`, `request-failed`, `withheld`, `didnt-finish`, `check-failed`, `request-run-failed`, `request-run-stop` or `no-sign`, or, for another reviewer, when the config's lines say its activity is one of these. Where the two skills differ, the steps say what **a skill that waits** (`/iwol:ship`, which watches the round end and acts on it) and **a skill that reads once** (`/iwol:beads-ship`, which reads each PR's state once per run) do. The full text of a notice, with its quoted error and run link, is in `--bodies` or `gh api repos/{owner}/{repo}/issues/comments/<comment id> --jq .body`.

### `timeout`: nothing after 20 minutes

Tell the user instead of polling indefinitely.

### `request-failed`: the request didn't parse

For the shared review workflow, a bot comment starting "Review request failed:" on v2, or "Claude review request failed:" on v1 and in replies from before v2. It doesn't count as a request.

- **A skill that waits:** fix the request comment and post it again. On v2 the reply says what to fix, such as `oauth` and `api-key` now being `sub` and `api`.
- **A skill that reads once:** a plain request always parses, so the options it named were wrong (asked for in an earlier run, or typed by hand), or something else broke. Stop and ask the user what to request, quoting the reply's error and its run link, and post nothing on that PR until they say. Then request with the options they give, and don't reuse the failed request's options unless they say so.

### `withheld`: the review's output was withheld

For the shared review workflow on v2, a bot comment starting "Review output withheld:", plus a red review check for an automatic review. The review ran, but its output held a credential-shaped string, so the workflow posted no summary. The round is over and isn't clean. Don't retry: the same diff would likely trip it again. Stop and tell the user, with the run link the notice gives, and suggest they check the PR's diff for a secret that shouldn't be there. Post no further request on that PR until they say. Its red check isn't a failed review check: the script already puts the notice above it.

### `didnt-finish`, `check-failed` or `request-run-failed`: the review didn't finish

The run failed, hit its time limit, or was cancelled. That's one of these:
- a didn't-finish reply (for the shared review workflow, starting "Review didn't finish" on v2, or "Claude review didn't finish" on v1 and in replies from before v2);
- a failed review check the `Usage limit:` signal names (for the shared review workflow, a red request check counts only with a skipped review check, and a red checks job never does);
- a request's own run that the `Usage limit:` line counts as failed in the full form, or *With a picker job* in `shared-review-workflow.md` in the facts form (for the shared review workflow with a picker job, a request with no 👀 whose run concluded `failure`, `cancelled` or `timed_out`);
- a reply saying the reviewer has hit its usage limit.

None of them counts as a review.

First look for the error, where the `Usage limit:` signal says each engine quotes it: in the reply, in a red check's annotation (`gh run view <run-id>` lists it), or only in the run log (`gh run view <run-id> --log-failed`). In the facts form, that's *Usage limit and other failures* in `shared-review-workflow.md`, which also names the errors a retry won't fix, such as a Codex or Antigravity login that has gone stale. A red check's run is in its `check` line's link, or `gh run list --workflow <review workflow> --branch <branch>` finds it.

Then:

- **An error a retry won't fix**, such as a usage limit, a billing error like "Credit balance is too low", a rejected credential, or a stale login the signal says only the user can renew: don't retry. Stop and tell the user, quoting the error, and retry, as below, only once they say it's sorted, even when the failure was itself a retry's.
- **No error, or one a retry may fix**, such as an overloaded API: retry once, the way the `Usage limit:` signal says.
  - **A failed automatic or toggle-triggered review** (a red review check): re-run the whole run with `gh run rerun <run-id>`. Not `--failed`: that keeps the runner picked on the first attempt, so a review that failed because that runner went offline would wait for it again; re-running all jobs lets any runner-picking job pick again. It also clears the red check, which a request comment can't.
  - **A failed requested review:** post the request again (*Requesting a review*).

  If the retry fails too, stop and give the user the run links.

A skill that reads once can't watch its retry, so it records each retry as it makes it, those the user OKs included: `bd comments add <bead-id> "Review retried on PR #<n> at <head sha>"`, or on the sub-epic for a wave's refresh PR. On a head such a comment names, only a failure after the latest one counts: a failure reply posted after it, a red review check (the rerun replaced the one it retried), or the retry request's own run that counts as failed (the `Usage limit:` line in the full form, *With a picker job* in the facts form). A later run that finds such a failure, quoting no error or one a retry may fix, doesn't retry again: it tells the user, with the run link.

### `no-sign` or `request-run-stop`: a request that goes nowhere

The script reports these only with `--picker` or `--request-runs`, once a request has had no 👀 for `--no-sign-after` minutes; a request's own run that's still going stays `pending`. (Without a picker job, see *Reading the review's state* for a request with no 👀.)

- **`request-run-stop <conclusion>`:** the request's own run ended without failing: `startup_failure`, where GitHub refused to start it (for example because a ref the stub calls stopped declaring an input or secret it passes), `skipped`, where the comment didn't pass the picker's filter, or `success` with still no 👀 or summary. Or `request-run-stop none`: no run matches the comment. Another request would end the same way: stop and tell the user, with the run's link, and post no further request on that PR until they say.
- **`no-sign`:** without the stub's `run-name:`, no run can be tied to its comment: stop and tell the user, with the request comment's link, and post no further request on that PR until they say.

A skill that reads once reports a request with no in-progress sign that's under 5 minutes old as "requested, not picked up yet", leaves that PR for its next run, and doesn't request again.

## An earlier round's execution log

Read this when a finding looks like something an earlier pass should have caught: read that round's execution log before calling it a reviewer miss.

Each run uploads the 14-day artifact the `Usage limit:` signal names (for the shared review workflow, `code-review-pr<PR>-<reviewed head>-attempt<run attempt>` on v2, and `claude-review-pr…` on v1 and for runs from before v2). It holds the reviewer's execution log (for a Claude review, every tool call, plus the result block's `permission_denials` list and `total_cost_usd`; a Codex review holds only its final message, `codex-final-message.json`, in its place, and an Antigravity review agy's step log, `antigravity-steps.jsonl`, with each file it read and whether the read was refused), the check outputs and the diffs it read (`pr-diff/`). On v2 it's missing when the summary was withheld or a file in it held a credential-shaped string.

The artifact name is the handle: comment-triggered runs are listed under `main`, not the PR's branch, so filtering runs by branch misses them. List the repository's artifacts and keep the ones for that round's reviewed head (the full SHA from its summary's footer):

```
gh api --paginate 'repos/{owner}/{repo}/actions/artifacts?per_page=100' --jq '.artifacts[] | select(.name | startswith("code-review-pr<PR>-<reviewed head>") or startswith("claude-review-pr<PR>-<reviewed head>")) | "\(.workflow_run.id) \(.name)"'
gh run download <run-id> -n <name> -D <dir>
```

Each output line gives a workflow run id and the artifact name; download each one you need into its own new directory with the second command.
