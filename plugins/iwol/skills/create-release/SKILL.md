---
name: create-release
description: 'Cut a production release by merging the Release PR that release-please keeps open on the base branch. Finds the PR by its configured head branch, shows its version and changelog, reads the SQL of the release''s new database migrations for destructive statements, merges only on the user''s explicit go-ahead, then watches the release workflow create the `vX.Y.Z` tag and the GitHub Release, watches the tag''s deploy run when the config names a deploy workflow, and verifies production through the configured version URL when the config names one. Use when the user runs /iwol:create-release or asks to "cut a release", "release", "deploy to production", "ship to production", "merge the release PR", or otherwise wants what has merged into the base branch released to production. Reads the repository''s release settings from .claude/iwol-config.md.'
---

# /iwol:create-release

Release what has merged into the base branch to production. release-please keeps one Release PR open on the base branch: its title carries the next version and its body is that version's changelog entry. Merging it is the only way to release:

1. The merge's push runs the release workflow, which creates the `vX.Y.Z` tag and the GitHub Release.
2. When the config names a deploy workflow, the tag push runs it, and it passes its gate and then deploys to production. Other workflows may run on the tag too.
3. When the config names a production version URL, the skill checks that production reports the new version.

A repository whose releases deploy nothing (its config's **Deploy workflow** and **Production version** say `none`) stops after the first: the skill watches the release workflow's run and reports the tag and the GitHub Release. When the deploy workflow is the release workflow itself, because its only deploy step is moving a `v<major>` tag, the skill also reports that tag move.

Run this only when the user asks to release or deploy to production. Never merge the Release PR just because the base branch looks ready. Nothing pushes to the base branch directly: every change reaches it through a reviewed PR, and a release is cut only by merging the Release PR.

## Config

Read `.claude/iwol-config.md` first. It holds everything specific to this repository. If it's missing, stop and ask the user to run `/iwol:setup`, which creates it, giving the command in a `text` block.

Then look at its Releases section:

- **`Releases: none`:** say this repository has no release flow, and stop. Change nothing.
- **Otherwise,** take these values from it. If any is missing, as in a config written before the field existed, stop and ask the user to run `/iwol:setup` to add it, giving the command in a `text` block. Don't guess a value. A field that says `none` where the list below allows it is set, not missing.
  - **Release PR branch:** the Release PR's head branch.
  - **Release workflow:** the workflow file that creates the tag and the GitHub Release.
  - **Deploy workflow:** the workflow file the tag push runs, and what gates its deploy. It may be `none`, or the release workflow itself when the only deploy step is moving a `v<major>` tag. Both are valid values, not missing ones: step 5 then watches only the release workflow's run.
  - **Production version:** the URL that reports the running build's version, and the shape of its response. It may be `none`, a valid value for a repository whose releases deploy nothing: step 6 is then skipped and the report gives the tag and the GitHub Release instead.
  - **Migrations to check before a release:** the directories whose new migrations the release must be inspected for, or `none`.
  - **Rollback:** where rolling back is documented, or `none`.

From the Git and GitHub section take the base branch (**Base branch**) and the **Merge method**. From the CI section take **Runs on** and **Recovering a stuck run**. Below, `main` means the base branch the config names, and `origin/main` means that branch on `origin`. `<release-branch>`, `<release-workflow>` and `<deploy-workflow>` mean the config's values. "No separate deploy workflow" below means **Deploy workflow** is `none` or names the release workflow itself.

## Steps

### 1. Sync `main`

```
git fetch origin
git checkout main
git pull --ff-only origin main
```

If it can't fast-forward, stop and tell the user. Don't merge or rebase over other people's commits.

In a linked worktree, `main` is usually checked out in the main checkout, so `git checkout main` fails. You're in a linked worktree when the two lines this prints are different absolute paths. It needs git 2.31 or later; `--path-format=absolute` is what keeps the main checkout from looking like a linked worktree when you run it from a subdirectory:

```
git rev-parse --path-format=absolute --git-dir --git-common-dir
```

Run only the fetch there. Every later step reads `origin/main`, not the local branch.

### 2. Find the Release PR

Run the preflight, which makes this step's reads and checks and changes nothing:

```
bash <this skill's folder>/scripts/release-preflight.sh find <release-branch> <release-workflow> <base branch>
```

**First it makes sure release-please has caught up with `main`,** whatever the PR list will return, because release-please may not have opened or updated the Release PR for the latest push yet. It trusts the Release PR only when the latest release run on `main` is for `origin/main`'s commit, is `completed` and concluded `success`, and it gives a run for the latest push about two minutes to appear. Then it lists the open PRs on `<release-branch>`. `--head` matches the branch's name only, so a PR from a fork can be listed too: it accepts exactly one PR, whose `isCrossRepository` is `false` and which carries release-please's `autorelease: pending` label.

Go by its exit status:

- **0, a Release PR to show.** It printed `main=`, `run=`, `pr=`, `url=`, `head=`, `title=`, `version=` and `tag=`. Note `head`, the PR's `headRefOid`: step 4 pins the merge to it. Note `main`, the commit `origin/main` was at: step 4 checks it hasn't moved.
- **3, the release run isn't `completed`.** Watch the run it printed as `run=`, check that it succeeded (report it and stop if it didn't), then run the preflight again:

  ```
  gh run watch <run-id> --exit-status
  ```

- **2, no Release PR is open.** Report that nothing releasable has merged since the last tag and stop. Only `feat`, `fix`, `perf`, `revert` and dependency commits open one. `chore`, `ci`, `docs`, `refactor`, `test` and `style` commits don't, however many have merged.
- **1, a check failed.** The last line starts `stop:` and says which: no run for the latest push appeared, the run completed with another conclusion, or the PR isn't the one Release PR (a second PR, a fork PR, a PR without that label). Stop and show the user the run or the PR.

### 3. Show the release

- **Version:** the PR title carries it (e.g. `chore(main): release 1.11.0`), and the preflight printed it as `version=`. Note `X.Y.Z` for the later steps; the tag will be `vX.Y.Z`.
- **Changelog:** summarise the PR body (`gh pr view <PR> --json body --jq .body`), which is the changelog entry for this version. Group it the way the body does (features, bug fixes, and so on), and include the PR URL.
- **Commit read:** the commit `origin/main` was at when the preflight ran, its `main=` line. Step 4 checks it hasn't moved before merging.

**Check the tag format.** This skill supports only v-prefixed tags (`vX.Y.Z`). Stop and tell the user, before merging, when the release's tag would be different, for example `<component>-vX.Y.Z`, which is what release-please creates for a release with a component unless `include-component-in-tag` is `false`. Look at `release-please-config.json` for a component on the release without that setting, at whether the compare link in the Release PR body names v-prefixed tags, and at the repository's existing release tags (`git ls-remote --tags --refs origin`).

**Check that the tag doesn't exist yet.** A hand-cut hotfix tag never updates `main`'s release manifest, so release-please can propose a version that's already released. The config's **Rollback** pointer, or the repository's release docs, may describe hand-cut hotfix tags. The preflight read the remote's tags (`git ls-remote --exit-code --tags origin "refs/tags/vX.Y.Z"`) and printed the result as `tag=`.

`tag=free` means the tag is free. On `tag=exists`, stop and don't merge. Merging would push no tag, so `main`'s changes would never deploy, and step 5 would find the old tag's green deploy run and report success. Tell the user to land a PR on `main` through the repository's normal PR flow with a `Release-As: <next version>` footer in the body of the commit that reaches `main`, then run this skill again once the Release PR shows that version. Give the PR skill in a `text` block:

```text
/iwol:ship
```

Tell them to ask `/iwol:ship` for the `Release-As` override when it merges that PR, and don't merge it from here or hand them a merge command of your own. With `Merge method: squash`, the squash commit's body starts blank, so a footer in a branch commit would never reach `main`; `/iwol:ship` puts the footer in the commit that does, under either merge method, and pins the merge to the head it checked.

**Check the release for migrations.** If the config's migration directories are `none`, skip this check and say the repository has none to check. Otherwise, the release's deploy may apply pending migrations before the new build takes traffic, so the build still serving runs against the new schema until cutover. Find the last released tag reachable from `origin/main`:

```
git describe --tags --abbrev=0 --match 'v[0-9]*' origin/main
```

If it finds no tag (no `v` release yet), say there's no earlier release to diff against, and ask the user whether production already runs a build of this repository. If it does, use the commit it runs in place of `<last-tag>` below. If nothing is deployed yet, list every migration under the configured directories instead (`git ls-tree -r --name-only origin/main -- <migration-dirs>`), read each one's SQL, and skip the two diffs below.

Then, with that tag (or the commit production runs) in place of `<last-tag>` and the config's migration directories in place of `<migration-dirs>`, list the migrations the release adds and read their SQL:

```
git diff --name-status <last-tag> origin/main -- <migration-dirs>
```

```
git diff <last-tag> origin/main -- <migration-dirs>
```

**Read the SQL of every migration the release adds,** under every configured directory. Migration names are often generic, so judge by the statements themselves. Report:

- drops of a table, column or index;
- renames of a table or column;
- column type changes;
- new non-null columns without a default.

For each of these, tell the user what breaks while the old build serves against the new schema (e.g. queries that still read a dropped or renamed column), and what breaks on a rollback, since redeploying an older build doesn't undo the migration (`rollback.md`, next to this file, says more). If the release adds no migrations, say so.

### 4. Merge on an explicit go-ahead

Ask the user to confirm, and merge only on an explicit go-ahead such as "merge it" or "go ahead and deploy". A clean changelog or an earlier "release when ready" isn't one. Production always needs the user's word at merge time.

The go-ahead can take a while, so check that nothing moved since the user saw the release. Right before the merge, run the preflight's second mode as a command of its own, with step 2's `main` and `head`. It fetches `origin` and reads `origin/main` and the PR again:

```
bash <this skill's folder>/scripts/release-preflight.sh recheck <release-branch> <PR> <main> <head> <base branch>
```

- **`unchanged`:** go on to the merge.
- **`stop: …`:** the PR's `headRefName` isn't exactly `<release-branch>`, its `isCrossRepository` is `true`, it no longer carries the `autorelease: pending` label, or it is no longer open. Don't merge: stop and show it to the user.
- **`moved: …`:** `origin/main` isn't the commit step 3 read, or the PR's head isn't the `headRefOid` from step 2. Don't merge: go back to step 2, including its check that the latest release run on `main` is for `origin/main`'s commit and has completed, re-run the checks, and ask again.

Then run the merge as a command of its own, never chained (`;`, `&&`, `|`) with anything else, using the config's merge method and pinned to that `headRefOid`:

```
gh pr merge <PR> --squash --delete-branch --match-head-commit <headRefOid>
```

With `Merge method: squash`, that is the command: drop `--delete-branch` when the config says GitHub deletes the branch on merge. With `Merge method: merge`, use `--merge` in place of `--squash`. release-please finds the merged Release PR by its branch and label, not by the commit message, so any merge commit is all it needs.

A permission classifier may block chained merge commands. If it still denies the merge, don't retry it in another form: ask the user to confirm again or merge it themselves. If the merge is refused because the PR's head no longer matches `<headRefOid>`, go back to step 2 as above. If the merge fails for another reason (a conflict, branch protection, a required check), report it.

Afterwards, in the main checkout, update `main` as a separate command:

```
git pull --ff-only origin main
```

### 5. Watch the tag and the deploy (or the release run)

The merge's push runs the release workflow, which creates the `vX.Y.Z` tag and the GitHub Release. Poll for that version's GitHub Release for up to about three minutes:

```
for _ in $(seq 36); do gh release view vX.Y.Z --json tagName,url,isPrerelease --jq '"\(.tagName) \(.url) prerelease=\(.isPrerelease)"' 2>/dev/null && break; sleep 5; done
```

If nothing prints, check the release run for the merge's commit, the merged Release PR's own merge commit (`gh pr view <PR> --json mergeCommit --jq .mergeCommit.oid`, then `gh run list --workflow <release-workflow> --commit <merge-commit> --json databaseId,status,conclusion,url`), and report what it shows. Don't create the tag or the GitHub Release yourself.

**With a separate deploy workflow,** find the tag's deploy run. For a tag push the run's branch field is the tag name, so filter on it (the run can take a few seconds to appear):

```
gh run list --workflow <deploy-workflow> --branch vX.Y.Z --limit 1 --json databaseId,status,conclusion,url
```

Watch it to completion as a background Bash command (`run_in_background`) with a long `timeout` (`3600000`, an hour), since the gate plus the deploy's build can outlast the foreground limit:

```
gh run watch <run-id> --exit-status
```

- **The run failed:** the gate (the config names what gates the deploy) or the deploy failed. Report which job and step failed (`gh run view <run-id> --log-failed`) and stop. Don't retry blindly; a red gate on a tag means `main` itself is broken.
- **The run is stuck in `queued`:** see [A stuck run](#a-stuck-run) below.

Other workflows the tag push runs don't gate the production deploy; mention them in the report only if one failed.

**With no separate deploy workflow** (**Deploy workflow** is `none` or the release workflow itself), there is no deploy run to find: don't look one up on the tag. Watch the release workflow's run for the merge commit on `main`, the same workflow step 2 checked for the Release PR. The merge commit is the merged Release PR's own merge commit, not `origin/main`, which a later merge can have moved past it; read it, then list the release runs for exactly that commit:

```
gh pr view <PR> --json mergeCommit --jq .mergeCommit.oid
gh run list --workflow <release-workflow> --commit <merge-commit> --json databaseId,status,conclusion,url
```

Take the run that lists (it can take a few seconds to appear; list again for up to about two minutes, and if it still doesn't appear, report that and stop). Watch it to completion as a background Bash command (`run_in_background`) with a long `timeout` (`3600000`, an hour):

```
gh run watch <run-id> --exit-status
```

- **The run failed:** report which job and step failed (`gh run view <run-id> --log-failed`) and stop. Don't retry blindly, and don't do by hand what the workflow didn't.
- **The run is stuck in `queued`:** see [A stuck run](#a-stuck-run) below.

**When the deploy workflow is the release workflow itself,** its deploy step moves the major tag, `v<major>` of the released version (`v1` for `1.4.0`). Once the run is green, confirm on the remote that the major tag now points at the release's commit, the commit `vX.Y.Z` points at. Annotated tags list a second, peeled line ending in `^{}` that names the commit; compare commits, so use the peeled line where a tag has one:

```
git ls-remote --tags origin | grep -E 'refs/tags/(v<major>|vX\.Y\.Z)(\^\{\})?$'
```

If the major tag is missing or names another commit, report both commits and stop; don't move the tag yourself.

#### A stuck run

A run, deploy or release, that stays `queued` depends on the config's CI section, its **Runs on** value. Check it with `gh run view <run-id> --json status,jobs --jq '.status, (.jobs[] | "\(.name): \(.status)")'`.

- **`Runs on: hosted`:** the run is only waiting for GitHub. Keep waiting, and report it if it stays queued.
- **`Runs on: self-hosted: …`:** a job still `queued` can be waiting for one of the repository's own runners, or only be queued behind their other work. Diagnose it as `../ship/queued-ci.md` says, taking its steps for a skill that waits, with the config's `Runs on:` line for how to tell. A run with a matching runner online is only queued behind other work: wait again, and don't cancel or re-run it. Recover a run only when that diagnosis calls for it, as the config's **Recovering a stuck run** (or the line itself) documents. If the config says `none` or `none documented` for how to recover it, report the stuck run and ask the user, in place of cancelling and re-running a release or deploy run on `queued-ci.md`'s own steps.

### 6. Verify production

**If the config's Production version is `none`,** skip this step: there's no version URL to check. Say so, and step 7 reports the tag and its GitHub Release in place of the version URL's result.

Otherwise, the config's **Production version** URL returns the running build's version, in the response shape the config describes. Allow a couple of minutes for the deploy's build to finish and take traffic after the deploy run goes green:

```
curl -s <production-version-url>
```

Expect the version to match step 3's `X.Y.Z`, in the config's response shape, with none of the extra suffix the config says other builds add. If it still shows the previous version after a few minutes, check the build logs on the deploy host before calling it a failure; a slow build isn't one.

### 7. Report

Give the user:

- the version;
- the Release PR URL;
- the tag (`vX.Y.Z`) and its GitHub Release URL;
- with a separate deploy workflow, the deploy run URL and its result; with none, the release workflow run's URL and its result;
- when the deploy workflow is the release workflow itself, the major tag it moved (`v<major>`) and the commit it now points at, confirmed to be the release's commit;
- the version URL's result, or that it's still pending; with `Production version: none`, that there's no version URL to check, so the tag and its GitHub Release above are the release's result.

## Rollback

Do this only when the user asks. Read `rollback.md`, next to this file, and follow it: it covers the config's **Rollback** pointer, when a dispatch of the deploy workflow is allowed, the check afterwards, and why no rollback reverses a database migration.

## Guardrails

- **Only the release workflow and release-please write releases.** Never create a tag or a GitHub Release by hand (no `git tag`, no `git push` of a tag, no `gh release create`), never push to `main` directly, and never edit the Release PR's branch, which release-please rewrites on every push to `main`.
- **Merge only the Release PR, only on the user's explicit go-ahead at merge time, and only while steps 2 to 4's checks hold:** its head is the config's Release PR branch, it isn't from a fork, it carries the `autorelease: pending` label, its `vX.Y.Z` tag is v-prefixed and doesn't exist yet, and neither it nor `main` moved since step 3 read them. Any other PR into `main` goes through the repository's normal PR flow (`/iwol:ship`).
- **Never use admin or force options:** no `--admin` merges, no force-pushes, no skipped hooks (`--no-verify`).
