#!/usr/bin/env bash
# release-preflight.sh: the checks /iwol:create-release makes before it shows a release (find) and again right
# before it merges (recheck). It only reads: it fetches origin and asks GitHub, and changes nothing.
#
# Usage:
#   release-preflight.sh find    <release-branch> <release-workflow> [<base-branch>]
#   release-preflight.sh recheck <release-branch> <PR> <main-sha> <head-sha> [<base-branch>]
#
# find prints key=value lines: main (the base branch's commit on origin), run (the release run for that commit),
# then pr, url, head, title, version and tag (free or exists) for the Release PR. Its exit status:
#   0  every check passed. Read tag=: the skill stops on tag=exists.
#   2  no Release PR is open: nothing releasable has merged since the last tag.
#   3  the release run for main's commit hasn't finished. Watch run=<id>, then run find again.
#   1  a check failed. The last line starts "stop:" and says why.
#
# recheck prints "unchanged" (exit 0) when the base branch and the PR are still at the commits given,
# "moved: ..." (exit 4) when either moved, or "stop: ..." (exit 1) when the PR is no longer the Release PR.
set -euo pipefail

usage() { sed -n '2,17p' "$0" | sed 's/^# \{0,1\}//'; exit 64; }
stop() { echo "stop: $*"; exit 1; }

LABEL="autorelease: pending"
# Each line: number, isCrossRepository, has the label, state, head branch, head commit, url, title (tab-separated).
PR_FIELDS='"\(.number)\t\(.isCrossRepository)\t\([.labels[].name] | index("'"$LABEL"'") != null)\t\(.state)\t\(.headRefName)\t\(.headRefOid)\t\(.url)\t\(.title)"'

find_release() {
  local branch=$1 workflow=$2 base=${3:-main}
  git fetch --quiet origin
  local main_sha run id status conclusion head_sha tries=0
  main_sha=$(git rev-parse "origin/$base")
  echo "main=$main_sha"

  # release-please may not have run for the latest push yet, so the Release PR is trusted only once the latest
  # release run on the base branch is for that branch's commit and succeeded.
  while :; do
    run=$(gh run list --workflow "$workflow" --branch "$base" --limit 1 \
      --json databaseId,status,conclusion,headSha \
      --jq '.[0] // {} | "\(.databaseId) \(.status) \(if (.conclusion // "") == "" then "-" else .conclusion end) \(.headSha)"')
    # An unfinished run has an empty conclusion, printed as `-` so the fields don't shift.
    read -r id status conclusion head_sha <<<"$run"
    [ "$head_sha" = "$main_sha" ] && break
    tries=$((tries + 1))
    [ "$tries" -ge 12 ] && stop "no run of $workflow for $base's commit $main_sha appeared within two minutes (latest run: $run)"
    sleep 10
  done
  echo "run=$id"
  if [ "$status" != "completed" ]; then
    echo "wait: release run $id is $status"
    exit 3
  fi
  [ "$conclusion" = "success" ] || stop "release run $id concluded $conclusion"

  # --head matches the branch's name only, so a fork's PR can be listed too.
  local prs count number cross labelled state head_branch head url title
  prs=$(gh pr list --state "${RELEASE_PREFLIGHT_PR_STATE:-open}" --head "$branch" \
    --json number,title,url,state,headRefName,headRefOid,isCrossRepository,labels --jq ".[] | $PR_FIELDS")
  if [ -z "$prs" ]; then
    echo "none: no Release PR is open on $branch"
    exit 2
  fi
  count=$(printf '%s\n' "$prs" | wc -l | tr -d ' ')
  if [ "$count" -ne 1 ] && [ -z "${RELEASE_PREFLIGHT_PR_STATE:-}" ]; then
    printf '%s\n' "$prs" | cut -f1,7,8
    stop "$count PRs are open on $branch; expected exactly one"
  fi
  IFS=$'\t' read -r number cross labelled state head_branch head url title <<<"$(printf '%s\n' "$prs" | head -1)"
  echo "pr=$number"
  echo "url=$url"
  echo "head=$head"
  echo "title=$title"
  [ "$cross" = "false" ] || stop "PR $number comes from a fork"
  [ "$labelled" = "true" ] || stop "PR $number doesn't carry the '$LABEL' label"

  local version rc=0
  version=$(printf '%s\n' "$title" | grep -oE '[0-9]+\.[0-9]+\.[0-9]+[0-9A-Za-z.+-]*' | head -1 || true)
  [ -n "$version" ] || stop "no version found in the PR title: $title"
  echo "version=$version"
  # A hand-cut hotfix tag never updates the release manifest, so the proposed version can already be released.
  git ls-remote --exit-code --tags origin "refs/tags/v$version" >/dev/null 2>&1 || rc=$?
  case "$rc" in
    0) echo "tag=exists" ;;
    2) echo "tag=free" ;;
    *) stop "couldn't read origin's tags (git ls-remote exited $rc)" ;;
  esac
}

recheck() {
  local branch=$1 pr=$2 main_sha=$3 head_sha=$4 base=${5:-main}
  git fetch --quiet origin
  local now_main line number cross labelled state head_branch head url title
  now_main=$(git rev-parse "origin/$base")
  line=$(gh pr view "$pr" --json number,title,url,state,headRefName,headRefOid,isCrossRepository,labels --jq "$PR_FIELDS")
  IFS=$'\t' read -r number cross labelled state head_branch head url title <<<"$line"
  [ "$head_branch" = "$branch" ] || stop "PR $pr's head branch is $head_branch, not $branch"
  [ "$cross" = "false" ] || stop "PR $pr comes from a fork"
  [ "$labelled" = "true" ] || stop "PR $pr no longer carries the '$LABEL' label"
  [ "$state" = "OPEN" ] || stop "PR $pr is $state"
  if [ "$now_main" != "$main_sha" ]; then
    echo "moved: origin/$base is now $now_main, was $main_sha"
    exit 4
  fi
  if [ "$head" != "$head_sha" ]; then
    echo "moved: PR $pr's head is now $head, was $head_sha"
    exit 4
  fi
  echo "unchanged"
}

case "${1:-}" in
  find) [ $# -ge 3 ] || usage; shift; find_release "$@" ;;
  recheck) [ $# -ge 5 ] || usage; shift; recheck "$@" ;;
  *) usage ;;
esac
