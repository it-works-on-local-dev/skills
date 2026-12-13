# CI failures and queued CI

Read this when a gating CI job on a PR's head is still `queued` or has failed (Step 1, *Stage — Triage*), or when the CI run on `main` that tells whether the merged wave is green is queued or failed (*Stage — Close the wave* in `close-and-cleanup.md`). Under `CI: none` none of this applies.

## A queued gating job

When one of the config's gating jobs on a PR's head, or on `main` in *Stage — Close the wave*, is still `queued`, read its run once: on a PR, the check's `link` names the run (`…/actions/runs/<run-id>/job/…`), and on `main`, *Close the wave*'s `gh run list` does. `gh run view <run-id> --json startedAt,jobs --jq '.startedAt, (.jobs[] | "\(.name): \(.status)")'` gives when it started and its jobs. `startedAt` is the latest attempt's start, so a re-run starts the clock again.

- **Under `hosted`, or a run that started 10 minutes ago or less:** the job is only waiting. Report it as "CI queued"; the waiting is *Ending a run*'s, and the next run reads it again.
- **Under `self-hosted`, and a run that started more than 10 minutes ago:** the job may be waiting for one of the repository's own runners that isn't coming. Run the diagnosis in `../ship/queued-ci.md` once, taking its steps for a skill that reads once, with the config's `Runs on:` line for how to tell and its `Recovering a stuck run:` line for where recovering one is documented:
  - **A matching runner is online:** report "CI queued behind other work", and leave the waiting to *Ending a run*.
  - **Every matching runner listed is `offline`, and every listing ran:** with the user's OK, recover the run as *Recovering the run* there says: cancel it, then re-run all its jobs. The next run reads the re-run.
  - **A listing errors, or no matching runner is listed at all:** ask the user whether the runner's machine is up. If it is, report the job as queued, and leave the waiting to *Ending a run*; if not, recover the run with their OK, as above.

  A job this diagnosis reports as stuck, or leaves to the user, isn't watched.

## Re-running a run

A failing check caused by flaky infrastructure, a timeout or a cancellation, not by the code, is re-run with the user's OK, and always as the whole run: `gh run rerun <run-id>`, not `--failed`. `--failed` keeps the runner a picker job chose the first time, so a run that failed because that runner went offline would wait for it again, while re-running all jobs lets the picker pick again.

## Broken by another PR, on a PR

A failing check whose cause is in code a PR from outside the wave changed on `main`, not in this bead's code. A PR's `pull_request` run tests the PR merged with `main` as `main` stood when the run started, unless a job checks out the PR's head alone, so once another PR breaks `main`, every PR's run that starts after that fails the same way. A re-run keeps the original run's commit, so it tests that same `main` again.

To sort one, read `main`'s CI once for the whole triage: run `git fetch origin`, then `gh run list --workflow <workflow file> --branch main --event push --limit 50 --json databaseId,headSha,status,conclusion`, with the CI section's workflow file. The list is newest first; `--event push` keeps only runs from pushes to `main`, and naming the workflow keeps any other workflow's run from standing in for CI. Below, **the tested `main`** is the `main` the PR's run tested, read from the failing job's log (`gh run view --job <job-id> --log`, with the job id from the check's `link`) and from the run's head and start, `<PR head>` and `<createdAt>` (`gh run view <run-id> --json headSha,createdAt`):

- The checkout step ends with `git log -1 --format=%H` (`--format='%H'` before actions/checkout v4.2.0, which prints the sha in quotes), and the line after it is the full sha of the commit the job checked out. Take the first one in the log, the first checkout's, with `grep -m1 -A1 -E "log -1 --format='?%H'?\$" | tail -1 | grep -oE '[0-9a-f]{40}'`, which matches a Windows runner's `git.exe" log -1 …` too. Go by that commit, not by the first `HEAD is now at` line: on a self-hosted runner that reuses its workspace, the checkout first prints lines naming the previous job's commit.
- If the commit is `<PR head>`, the job tested the PR's head alone, by sha or by branch, and the tested `main` is `git merge-base <PR head> origin/main`.
- Otherwise it's the run's test merge commit, and the `HEAD is now at <short sha> Merge <head sha> into <base sha>` line whose `<short sha>` starts it gives the tested `main` as that `<base sha>`.
- If neither holds, as for a job with no checkout step, the tested `main` is the last commit on `main` from before the run started, `git log --first-parent -1 --format=%H --until=<createdAt> origin/main`, which reaches what that run tested even on a reused branch, after a reopen or after a hand push.

Then:

- **Find the commit.** Take the latest completed run in that list on the tested `main` or an earlier commit (`git merge-base --is-ancestor <that run's headSha> <tested main>` succeeds). If it failed the same way, `main` itself broke: find the commit as **Broken by another PR** under *A red run on `main`* below does, with that run as the run that tells. Otherwise only the PR's merge with `main` breaks, between this bead's code and a change `main` gained, such as a function that change renamed that the bead's code still calls. The branch usually took that change in just before the push the run tested, so look at the latest commits up to the tested `main` that changed the files the failure names or the code it calls: `git log --first-parent --format='%H %s' -10 <tested main> -- <files>`. Name the commit's PR with the `gh api` call below, or, for a commit pushed straight to `main`, the commit and its author. A commit that is one of the wave's merges (a bead's `Merged in PR` commit) isn't from another PR: merged wave code no open bead owns is a **Repair**.
- **Already fixed on `main`:** `git log --first-parent --format='%H %s' <tested main>..origin/main` shows a fix or revert of that commit, and, if `main` itself broke, the list's latest completed run passed. The PR's branch doesn't have that fix yet, so do **Sync with main** on the PR: its push starts a run on the fixed `main`.
- **Not fixed yet:** when the break is between that PR and the wave's own code (this bead's, or a merged bead's on `main`), first ask the user which side fixes it: the wave, as a **Fix** in this bead's own files or a **Repair** for merged beads' files, or that PR. When it's that PR's to fix:
  - Don't offer a re-run: it fails the same way.
  - Don't create a repair bead or a `Finding` comment: the wave doesn't own that code, so its fix doesn't belong in this wave.
  - Tell the user which PR broke the check (its number, title, link and commit), and that it has to be fixed or reverted on `main`, outside this wave, such as by its author or in a session of its own with `/iwol:ship`. The PR stays unmerged until its check passes: once the fix is on `main`, a later run finds it as above and syncs the PR. Don't wait for it.

## A red run on `main`

When the run that tells (step 2 of *Stage — Close the wave*) completed with any conclusion but `success`, nothing closes. Show the user the failure and sort it out with them:

- **Flaky** (infrastructure, a timeout, a cancellation, such as a recovery whose re-run GitHub refused while the cancellation was still finishing): re-run the whole run with their OK, as *Re-running a run* says, then end the run as *Ending a run* in `SKILL.md` says, which watches the re-run; the next run checks it again.
- **Broken by another PR**: the failure is in code a PR from outside the wave changed, not in the wave's, as when that PR merged after the wave's merges and the run that tells is on its commit or a later one. Find that PR among the commits the run covers, leaving out the wave's merges. `--first-parent` keeps to `main`'s own commits, so under `merge` a bead branch's commits don't show up as outside ones. When an older run in the same list covers every one of the wave's merges that the run that tells covers, and passed, `main` was green with the wave there, so the break is in `git log --first-parent --format='%H %s' <that run's headSha>..<headSha>`; otherwise look at the latest commits that changed the files the failure names, `git log --first-parent --format='%H %s' -10 <headSha> -- <files>`. `gh api 'repos/{owner}/{repo}/commits/<sha>/pulls' --jq '.[] | "#\(.number) \(.title) \(.html_url)"'` names the PR a commit came from. For a commit pushed straight to `main` it prints nothing: name the commit and its author instead (`git log -1 --format='%H %an %s' <sha>`), and handle it as that PR below.

  When the break is between that PR and the wave's own code, such as a function the PR renamed that a bead's code still calls, first ask the user which side fixes it: the wave, with a repair bead whose `Files:` comment lists only the wave's own files, as under **Caused by the wave**, or that PR, as below. When it's that PR's to fix:
  - Don't offer a re-run: the code on `main` is broken, so a re-run fails the same way.
  - Don't create a repair bead or a `Finding` comment: the wave doesn't own that code, so its fix doesn't belong in this wave.
  - Tell the user which PR broke `main` (its number, title, link and commit) and what has to happen before the wave can close: that PR fixed or reverted on `main`, outside this wave, such as by its author or in a session of its own with `/iwol:ship`. The push that lands the fix gets a run that covers the wave's merges too; once it passes, the next run of this skill reads it as the run that tells and closes the wave. End the run as *Ending a run* says; it doesn't watch for that fix.
- **Caused by the wave**, such as two merged beads that only break together: create a repair bead under the sub-epic (`bd create --parent <sub-epic> --no-inherit-labels`, with `agent:`, `effort:` and `code-change` labels). Add a `Finding [CI, main]` comment describing the failure (its `Re-test:` the line of any manual test step that covers it, or `none`), and a `Files:` comment listing the files the repair needs. Their beads' PRs have merged, so no open PR owns them.

  Then do a **Fix round** for the repair bead and **Open the PRs** for it. The wave closes once its PR merges, any refresh it then needs has merged (see `generated-once-per-wave.md`), and `main` is green.
