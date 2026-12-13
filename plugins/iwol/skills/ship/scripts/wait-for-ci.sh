#!/usr/bin/env bash
# wait-for-ci.sh: wait for the CI run on one commit, and print how it ended.
#
# Usage:
#   bash wait-for-ci.sh [--sha <sha> | --pr <PR>] [--minutes <n>] <workflow file>
#
#   <workflow file>  the workflow the config's CI section names, such as ci.yml
#   --sha <sha>      the commit to wait on, as its full 40-character SHA
#                    (default: `git rev-parse HEAD`, the commit just pushed)
#   --pr <PR>        wait on the PR's head instead, as when merging from a checkout
#                    that's on another branch
#   --minutes <n>    give up after n minutes (default 20)
#
# Every 30 seconds it looks the run up with `gh run list --workflow <file> --commit <sha>`.
# When the run completes, it prints
#   <run id> completed <conclusion>
# Once the time is up, it prints
#   not finished after <n> minutes: <run id> <status> <conclusion>
# followed by one `<job>: <status>` line per job. `null null null` there means no run
# started for the commit.
#
# Exit status: 0 once it has printed one of those. Non-zero, with a one-line reason, for
# bad arguments, a commit it can't work out, or three `gh` reads in a row that fail.
# Read-only. Start it in the background (run_in_background). It replaces the
# `Waiting for CI` loop that configs written before it carry.
set -euo pipefail

die() {
  printf 'wait-for-ci.sh: %s\n' "$*" >&2
  exit 1
}

usage() {
  sed -n '2,/^set -euo pipefail$/p' "$0" | sed '$d' | sed 's/^# \{0,1\}//'
}

sha=""
pr=""
minutes=20
workflow=""

while [ $# -gt 0 ]; do
  case "$1" in
    --sha) [ $# -ge 2 ] || die "--sha needs a value"; sha=$2; shift 2 ;;
    --pr) [ $# -ge 2 ] || die "--pr needs a value"; pr=$2; shift 2 ;;
    --minutes) [ $# -ge 2 ] || die "--minutes needs a value"; minutes=$2; shift 2 ;;
    -h|--help) usage; exit 0 ;;
    -*) die "unknown option $1 (see --help)" ;;
    *) [ -z "$workflow" ] || die "one workflow file only (got $workflow and $1)"; workflow=$1; shift ;;
  esac
done

[ -n "$workflow" ] || die "name the workflow file, such as ci.yml (see --help)"
case "$minutes" in ''|*[!0-9]*) die "--minutes takes a whole number, not $minutes" ;; esac
[ "$minutes" -ge 1 ] || die "--minutes has to be at least 1"
[ -z "$sha" ] || [ -z "$pr" ] || die "give --sha or --pr, not both"

if [ -n "$pr" ]; then
  case "$pr" in ''|*[!0-9]*) die "--pr takes a PR number, not $pr" ;; esac
  sha=$(gh pr view "$pr" --json headRefOid --jq .headRefOid) || die "couldn't read PR #$pr's head"
elif [ -z "$sha" ]; then
  sha=$(git rev-parse HEAD) || die "couldn't read HEAD"
fi
case "$sha" in *[!0-9a-f]*) die "need a full 40-character SHA, not '$sha'" ;; esac
[ "${#sha}" -eq 40 ] || die "need a full 40-character SHA, not '$sha'"

tmpdir=${TMPDIR:-/tmp}
errfile=$(mktemp "${tmpdir%/}/wait-for-ci.XXXXXX")
trap 'rm -f "$errfile"' EXIT

interval=30
attempts=$((minutes * 60 / interval))
run="null null null"
failures=0
attempt=0
while [ "$attempt" -lt "$attempts" ]; do
  attempt=$((attempt + 1))
  # gh prints hints on stderr, so only stdout is the run's line.
  if out=$(gh run list --workflow "$workflow" --commit "$sha" --json databaseId,status,conclusion \
      --jq '.[0] | "\(.databaseId) \(.status) \(.conclusion)"' 2>"$errfile"); then
    failures=0
    run=$out
    case "$run" in
      *" completed "*) printf '%s\n' "$run"; exit 0 ;;
    esac
  else
    failures=$((failures + 1))
    [ "$failures" -lt 3 ] || die "gh run list failed three times in a row: $(head -n 1 "$errfile")"
  fi
  sleep "$interval"
done

printf 'not finished after %s minutes: %s\n' "$minutes" "$run"
run_id=${run%% *}
if [ "$run_id" != null ]; then
  gh run view "$run_id" --json jobs --jq '.jobs[] | "\(.name): \(.status)"' ||
    printf "couldn't list run %s's jobs\n" "$run_id"
fi
exit 0
