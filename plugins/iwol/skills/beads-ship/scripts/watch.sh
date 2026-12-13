#!/usr/bin/env bash
# watch.sh: wait until what a /iwol:beads-ship run left pending has settled, or 30 minutes
# have passed, printing a line for each item as it settles. Read-only: it reads PRs, CI and
# reviews about once a minute, and diagnoses, fixes, re-runs and requests nothing.
#
# Usage:
#   bash watch.sh [options] --pr <spec> [--pr <spec> …]
#   bash watch.sh [options] --main-run <run id>
#   bash watch.sh [options] --main-head <sha>
#
#   --pr <n>,<head>,<round start>[,<request id>[,<pushed>[,<newer than>]]]
#        one PR, comma-separated, with - for a value it doesn't have: its number; the full head
#        SHA the run left it on; when its review round started; the id of the comment that
#        requested that round; when this run pushed the head, as the session noted it right
#        after the push; and, with --raw, the time after which the bot's activity ends the
#        round (default the round's start). Times are as `date -u +%Y-%m-%dT%H:%M:%SZ` prints
#        them.
#   --main-run <run id>  the CI run on the base branch that tells, still running or just re-run
#   --main-head <sha>    the base branch's head, which has no CI run yet; it landed at its
#                        committer date, which git reads, so fetch first
#
# Options, from the repository's .claude/iwol-config.md:
#   --base <branch>      the base branch, for --main-head (`Base branch:`; default main)
#   --bot <login>        the reviewer's REST login (Reviewer: line)
#   --marker <text>      what starts a summary's head line (default "Reviewed head: ")
#   --checks <regex>     the review's own check names, as review-status.sh takes them
#   --raw                the reviewer isn't the shared review workflow: review-status.sh runs
#                        with --raw, and any activity from the bot ends the round as `activity`
#   --no-review          `Reviewer: none`: watch only CI
#   --workflow <file>    the CI section's workflow file, such as ci.yml
#   --gating <job>       a gating job the CI section names; repeat for each
#   --no-ci              `CI: none`: watch only reviews
#   --minutes <n>        give up after n minutes (default 30)
#   --interval <s>       seconds between passes (default 60)
#   --no-sign-after <n>  minutes a request may go without its in-progress sign (default 5)
#   --ci-grace <n>       minutes after the head was pushed before a head with no CI run counts
#                        as `none`, as when a paths filter skips the PR (default 10)
#
# What settles:
#   A PR settles once it's merged or closed, or once both its CI and its review have.
#   CI: every gating job is listed on the head and none is pending: `passed`, or `failed` if
#     any failed or was cancelled. With none listed --ci-grace minutes after the head was
#     pushed (the latest of the head commit's committer date, the PR's creation and the noted
#     push; the watch's start stands in for a push the session didn't note) and no run of the
#     workflow for the head: `none`. A run whose gating jobs aren't listed yet is pending
#     while it runs; once it completes with them still unlisted, CI settles with its
#     conclusion: `passed` for success, `failed` for anything else.
#   Review: review-status.sh, from the round's start, reports a summary of the head
#     (`summary <clean|findings|partial|unknown>`), a summary whose head it can't read
#     (`summary <kind> unknown-head`), a didn't-finish notice or a failed review check
#     (`didn't finish`), or a withheld notice (`withheld`); with --raw, any activity from the
#     bot (`activity`). A summary of an older head doesn't end the round.
#   A request-failure reply (`request failed`), a request still without its 👀 --no-sign-after
#     minutes after it was posted (`no sign`; not with --raw, whose reviewer may show progress
#     another way), or a head that moved during the watch (`head moved`) ends the wait on that
#     PR at once, whatever its CI.
#   The base branch settles once its run has completed, or, with no run yet, once one of the
#     workflow's push runs on the head has completed, or --ci-grace minutes after it landed
#     with none.
#
# Output, tab-separated, printed as it goes:
#   watching  <what> until <HH:MM:SS UTC>
#   settled   #<n> ci <passed|failed|none|pending|-> review <…|none|pending|->, or
#             #<n> merged|closed, or main run <id> <status> <conclusion>, or main no run
#   status    <HH:MM:SS> pending: #<n> (ci, review), …        one per pass
#   pending   <the same fields as settled>                     at the end, for each item left
# A read that fails is noted on stderr, and its item stays as it was for that pass. A failed
# read of a PR's commit date or creation at the start only leaves its CI clock on the watch's
# start.
#
# Exit status: 0 once every item settled or the time ran out. Non-zero, with a one-line reason:
# on bad arguments, before it prints anything; or after three passes in a row in which every
# read failed (GitHub or the network down), once it has printed a `pending` line for each item
# left. Start it in the background (run_in_background) with a timeout above --minutes.
set -euo pipefail

die() {
  printf 'watch.sh: %s\n' "$*" >&2
  exit 1
}

usage() {
  sed -n '2,/^set -euo pipefail$/p' "$0" | sed '$d' | sed 's/^# \{0,1\}//'
}

is_number() {
  case "$1" in ''|*[!0-9]*) return 1 ;; esac
}

is_time() {
  printf '%s\n' "$1" | grep -E '^[0-9]{4}-[0-9]{2}-[0-9]{2}T[0-9]{2}:[0-9]{2}:[0-9]{2}Z$' >/dev/null
}

is_sha() {
  case "$1" in *[!0-9a-f]*) return 1 ;; esac
  [ "${#1}" -eq 40 ]
}

to_epoch() {
  date -u -j -f '%Y-%m-%dT%H:%M:%SZ' "$1" +%s 2>/dev/null || date -u -d "$1" +%s
}

tab=$(printf '\t')
here=$(cd "$(dirname "$0")" && pwd)
review_status="$here/../../ship/scripts/review-status.sh"

specs=()
base=main
raw=no
main_run=""
main_head=""
bot=""
marker="Reviewed head: "
marker_given=no
checks_re=""
no_review=no
workflow=""
gating=()
no_ci=no
minutes=30
interval=60
no_sign_after=5
ci_grace=10

while [ $# -gt 0 ]; do
  case "$1" in
    --pr) [ $# -ge 2 ] || die "--pr needs a spec (see --help)"; specs+=("$2"); shift 2 ;;
    --main-run) [ $# -ge 2 ] || die "--main-run needs a run id"; main_run=$2; shift 2 ;;
    --main-head) [ $# -ge 2 ] || die "--main-head needs a SHA"; main_head=$2; shift 2 ;;
    --base) [ $# -ge 2 ] || die "--base needs a branch"; base=$2; shift 2 ;;
    --bot) [ $# -ge 2 ] || die "--bot needs a value"; bot=$2; shift 2 ;;
    --marker) [ $# -ge 2 ] || die "--marker needs a value"; marker=$2; marker_given=yes; shift 2 ;;
    --checks) [ $# -ge 2 ] || die "--checks needs a value"; checks_re=$2; shift 2 ;;
    --raw) raw=yes; shift ;;
    --no-review) no_review=yes; shift ;;
    --workflow) [ $# -ge 2 ] || die "--workflow needs a file name"; workflow=$2; shift 2 ;;
    --gating) [ $# -ge 2 ] || die "--gating needs a job name"; gating+=("$2"); shift 2 ;;
    --no-ci) no_ci=yes; shift ;;
    --minutes) [ $# -ge 2 ] || die "--minutes needs a value"; minutes=$2; shift 2 ;;
    --interval) [ $# -ge 2 ] || die "--interval needs a value"; interval=$2; shift 2 ;;
    --no-sign-after) [ $# -ge 2 ] || die "--no-sign-after needs a value"; no_sign_after=$2; shift 2 ;;
    --ci-grace) [ $# -ge 2 ] || die "--ci-grace needs a value"; ci_grace=$2; shift 2 ;;
    -h|--help) usage; exit 0 ;;
    *) die "unknown argument $1 (see --help)" ;;
  esac
done

for v in "$minutes" "$interval" "$no_sign_after" "$ci_grace"; do
  is_number "$v" || die "--minutes, --interval, --no-sign-after and --ci-grace take whole numbers, not '$v'"
done
[ "$minutes" -ge 1 ] || die "--minutes has to be at least 1"
mode=""
[ ${#specs[@]} -eq 0 ] || mode="prs"
if [ -n "$main_run$main_head" ]; then
  [ -z "$mode" ] || die "watch PRs or main, not both"
  [ -z "$main_run" ] || [ -z "$main_head" ] || die "give --main-run or --main-head, not both"
  mode=main
fi
[ -n "$mode" ] || die "name what to watch: --pr, --main-run or --main-head (see --help)"
[ "$no_ci" = no ] || [ "$no_review" = no ] || die "with both CI: none and Reviewer: none there's nothing to watch"

if [ "$mode" = main ]; then
  [ "$no_ci" = no ] || die "under CI: none there's no run on main to watch"
  [ -n "$workflow" ] || [ -n "$main_run" ] || die "--main-head needs --workflow"
  [ -z "$main_run" ] || is_number "$main_run" || die "--main-run takes a run id, not '$main_run'"
  if [ -n "$main_head" ]; then
    is_sha "$main_head" || die "--main-head needs the full 40-character SHA, not '$main_head'"
    landed_epoch=$(git log -1 --format=%ct "$main_head" 2>/dev/null) ||
      die "git doesn't have $main_head: run git fetch origin first"
  fi
else
  if [ "$no_ci" = no ]; then
    [ -n "$workflow" ] || die "--workflow is needed to watch CI (or pass --no-ci under CI: none)"
    [ ${#gating[@]} -gt 0 ] || die "--gating is needed to watch CI: name each gating job"
  fi
  if [ "$no_review" = no ]; then
    [ -n "$bot" ] || die "--bot is needed to watch reviews (or pass --no-review under Reviewer: none)"
    [ -f "$review_status" ] || die "can't find review-status.sh at $review_status"
  fi
fi

tmpdir=${TMPDIR:-/tmp}
err=$(mktemp "${tmpdir%/}/watch.XXXXXX")
trap 'rm -f "$err"' EXIT

now() { date -u +%s; }
clock() { date -u -r "$1" +%H:%M:%S 2>/dev/null || date -u -d "@$1" +%H:%M:%S; }

start=$(now)
deadline=$((start + minutes * 60))
failed_reads=0
pass_failures=0
pass_reads=0

out() {
  local IFS="$tab"
  printf '%s\n' "$*"
}

# A read that failed: note it and let the pass go on. Three passes in a row in which every
# read failed end the watch.
note_failure() {
  printf 'watch.sh: %s failed: %s\n' "$1" "$(head -n 1 "$err")" >&2
  pass_failures=$((pass_failures + 1))
}

# ---------------------------------------------------------------------------------------------
# main: one run, or the first run for main's head.
# ---------------------------------------------------------------------------------------------
if [ "$mode" = main ]; then
  if [ -n "$main_run" ]; then what="$base's run $main_run"; else what="$base's head ${main_head:0:7}"; fi
  out watching "$what" "until $(clock "$deadline") UTC"
  landed_epoch=${landed_epoch:-0}
  run_id=$main_run
  line="main${tab}pending"
  while :; do
    pass_failures=0
    run_line=""
    if [ -n "$run_id" ]; then
      run_line=$(gh run view "$run_id" --json databaseId,status,conclusion \
        --jq '"\(.databaseId)\t\(.status)\t\(if (.conclusion // "") == "" then "-" else .conclusion end)"' 2>"$err") ||
        note_failure "gh run view $run_id"
    else
      run_line=$(gh run list --workflow "$workflow" --branch "$base" --event push --commit "$main_head" \
        --limit 1 --json databaseId,status,conclusion \
        --jq '.[0] | select(. != null) | "\(.databaseId)\t\(.status)\t\(if (.conclusion // "") == "" then "-" else .conclusion end)"' 2>"$err") ||
        note_failure "gh run list for $base's head"
    fi
    if [ "$pass_failures" -gt 0 ]; then
      failed_reads=$((failed_reads + 1))
      if [ "$failed_reads" -ge 3 ]; then
        out pending "$line"
        die "three passes in a row failed to read $base's CI; see the notes above"
      fi
    else
      failed_reads=0
      if [ -n "$run_line" ]; then
        IFS="$tab" read -r id status conclusion <<EOF
$run_line
EOF
        run_id=$id
        line="main${tab}run $id${tab}$status${tab}$conclusion"
        if [ "$status" = completed ]; then
          out settled "$line"
          exit 0
        fi
      elif [ "$(now)" -ge $((landed_epoch + ci_grace * 60)) ]; then
        out settled main "no run"
        exit 0
      fi
    fi
    t=$(now)
    if [ "$t" -ge "$deadline" ]; then
      out pending "$line"
      exit 0
    fi
    out status "$(clock "$t")" "pending: main"
    sleep "$interval"
  done
fi

# ---------------------------------------------------------------------------------------------
# PRs.
# ---------------------------------------------------------------------------------------------
pr_n=(); pr_head=(); pr_since=(); pr_req=(); pr_push=(); pr_newer=(); ci=(); review=(); settled=()
i=0
for spec in "${specs[@]}"; do
  IFS=, read -r n head since req pushed newer extra <<EOF
$spec
EOF
  [ -z "${extra:-}" ] || die "too many fields in --pr $spec (see --help)"
  is_number "$n" || die "--pr $spec: the PR number comes first"
  is_sha "$head" || die "--pr $spec: the head needs its full 40-character SHA"
  is_time "$since" || die "--pr $spec: the round's start needs the time in UTC, as 2026-12-10T09:30:00Z"
  req=${req:--}; pushed=${pushed:--}; newer=${newer:--}
  [ "$req" = - ] || is_number "$req" || die "--pr $spec: the request id is a number, or -"
  [ "$pushed" = - ] || is_time "$pushed" || die "--pr $spec: the push time is a UTC time, or -"
  [ "$newer" = - ] || is_time "$newer" || die "--pr $spec: the newer-than time is a UTC time, or -"
  [ "$newer" = - ] || [ "$raw" = yes ] || die "--pr $spec: a newer-than time is for --raw"
  pr_n[i]=$n; pr_head[i]=$head; pr_since[i]=$since; pr_req[i]=$req; pr_newer[i]=$newer
  # The CI clock: the latest of the head's commit, the PR's creation and the noted push, or the
  # watch's start in place of a push the session didn't note.
  committed=$(gh api "repos/{owner}/{repo}/commits/$head" --jq .commit.committer.date 2>"$err") ||
    { note_failure "reading commit $head"; committed=""; }
  created=$(gh pr view "$n" --json createdAt --jq .createdAt 2>"$err") ||
    { note_failure "reading PR #$n's creation"; created=""; }
  push=$start
  [ "$pushed" = - ] || push=$(to_epoch "$pushed")
  for t in "$committed" "$created"; do
    is_time "$t" || continue
    e=$(to_epoch "$t")
    [ "$e" -le "$push" ] || push=$e
  done
  pr_push[i]=$push
  if [ "$no_ci" = yes ]; then ci[i]=none; else ci[i]=pending; fi
  if [ "$no_review" = yes ]; then review[i]=none; else review[i]=pending; fi
  settled[i]=no
  i=$((i + 1))
done
count=$i

list=""
for ((i = 0; i < count; i++)); do list="$list${list:+, }#${pr_n[i]}"; done
out watching "$list" "until $(clock "$deadline") UTC"

line_for() { # the item's fields, as settled and pending lines give them
  case "${review[$1]}" in
    merged|closed) printf '#%s\t%s' "${pr_n[$1]}" "${review[$1]}" ;;
    *) printf '#%s\tci %s\treview %s' "${pr_n[$1]}" "${ci[$1]}" "${review[$1]}" ;;
  esac
}

read_ci() { # sets ci[i] for PR i, or leaves it pending
  local i=$1 n=${pr_n[$1]} head=${pr_head[$1]} checks job bucket listed=0 failed=no pending=no run
  pass_reads=$((pass_reads + 1))
  checks=$(gh pr checks "$n" --json name,bucket --jq '.[] | "\(.name)\t\(.bucket)"' 2>"$err") || true
  if [ -z "$checks" ] && [ -s "$err" ] && ! grep -q 'no checks reported' "$err"; then
    note_failure "gh pr checks $n"
    return 0
  fi
  for job in "${gating[@]}"; do
    bucket=$(awk -F "$tab" -v j="$job" '$1 == j { print $2 }' <<<"$checks")
    [ -n "$bucket" ] || continue
    listed=$((listed + 1))
    case "$bucket" in
      *pending*) pending=yes ;;
      *fail*|*cancel*) failed=yes ;;
    esac
  done
  if [ "$listed" -eq "${#gating[@]}" ] && [ "$pending" = no ]; then
    if [ "$failed" = yes ]; then ci[i]=failed; else ci[i]=passed; fi
    return 0
  fi
  [ "$pending" = no ] || return 0
  # Some gating job isn't listed: is a run of the workflow for this head going, done or absent?
  pass_reads=$((pass_reads + 1))
  if ! run=$(gh run list --workflow "$workflow" --commit "$head" --limit 1 --json status,conclusion \
      --jq '.[0] | select(. != null) | "\(.status)\t\(.conclusion // "-")"' 2>"$err"); then
    note_failure "gh run list for #$n's head"
    return 0
  fi
  if [ -n "$run" ]; then
    case "$run" in
      completed"$tab"success) if [ "$failed" = yes ]; then ci[i]=failed; else ci[i]=passed; fi ;;
      completed"$tab"*) ci[i]=failed ;;
    esac
  elif [ "$listed" -eq 0 ] && [ "$(now)" -ge $((pr_push[i] + ci_grace * 60)) ]; then
    ci[i]=none
  fi
}

read_review() { # sets review[i] for PR i, or leaves it pending
  local i=$1 n=${pr_n[$1]} args status round req_line eyes req_time
  args=(--bot "$bot" --since "${pr_since[i]}")
  [ "$raw" = yes ] && [ "$marker_given" = no ] || args+=(--marker "$marker")
  [ "${pr_req[i]}" = - ] || args+=(--request "${pr_req[i]}")
  [ -z "$checks_re" ] || args+=(--checks "$checks_re")
  [ "$raw" = no ] || args+=(--raw)
  [ "${pr_newer[i]}" = - ] || args+=(--newer-than "${pr_newer[i]}")
  pass_reads=$((pass_reads + 1))
  if ! status=$(bash "$review_status" "${args[@]}" "$n" 2>"$err"); then
    note_failure "review-status.sh for #$n"
    return 0
  fi
  round=$(grep "^round$tab" <<<"$status" | cut -f 2-)
  case "$round" in
    "summary${tab}on-head${tab}"*) review[i]="summary ${round##*"$tab"}"; return 0 ;;
    "summary${tab}unknown-head${tab}"*) review[i]="summary ${round##*"$tab"} unknown-head"; return 0 ;;
    request-failed) review[i]="request failed"; return 0 ;;
    didnt-finish|check-failed*) review[i]="didn't finish"; return 0 ;;
    withheld) review[i]=withheld; return 0 ;;
    activity) review[i]=activity; return 0 ;;
  esac
  # Still pending: has the request gone without its 👀 for too long? Only the shared review
  # workflow's 👀 means a review started.
  [ "$raw" = no ] || return 0
  req_line=$(grep "^request$tab" <<<"$status" || true)
  if [ -n "$req_line" ]; then
    IFS="$tab" read -r _ _ req_time _ eyes _ <<<"$req_line"
    if [ "$eyes" = no-eyes ] && [ "$(now)" -ge $(($(to_epoch "$req_time") + no_sign_after * 60)) ]; then
      review[i]="no sign"
    fi
  fi
}

give_up() { # print a pending line for each item left, then stop
  for ((i = 0; i < count; i++)); do
    [ "${settled[i]}" = yes ] || out pending "$(line_for "$i")"
  done
  die "$1"
}

while :; do
  pass_failures=0
  pass_reads=0
  for ((i = 0; i < count; i++)); do
    [ "${settled[i]}" = no ] || continue
    n=${pr_n[i]}
    pass_reads=$((pass_reads + 1))
    if ! pr_line=$(gh pr view "$n" --json state,headRefOid --jq '"\(.state)\t\(.headRefOid)"' 2>"$err"); then
      note_failure "gh pr view $n"
      continue
    fi
    state=${pr_line%%"$tab"*}
    head=${pr_line#*"$tab"}
    case "$state" in
      MERGED|CLOSED)
        if [ "$state" = MERGED ]; then review[i]=merged; else review[i]=closed; fi
        settled[i]=yes
        out settled "$(line_for "$i")"
        continue ;;
    esac
    [ "${ci[i]}" != pending ] || read_ci "$i"
    [ "${review[i]}" != pending ] || read_review "$i"
    if [ "$head" != "${pr_head[i]}" ]; then
      review[i]="head moved"
    fi
    case "${review[i]}" in
      "request failed"|"no sign"|"head moved") settled[i]=yes ;;
      pending) ;;
      *) [ "${ci[i]}" = pending ] || settled[i]=yes ;;
    esac
    [ "${settled[i]}" = no ] || out settled "$(line_for "$i")"
  done

  if [ "$pass_reads" -gt 0 ] && [ "$pass_failures" -ge "$pass_reads" ]; then
    failed_reads=$((failed_reads + 1))
    [ "$failed_reads" -lt 3 ] || give_up "three passes in a row in which every read failed; see the notes above"
  else
    failed_reads=0
  fi

  left=""
  for ((i = 0; i < count; i++)); do
    [ "${settled[i]}" = no ] || continue
    what=""
    [ "${ci[i]}" != pending ] || what="ci"
    [ "${review[i]}" != pending ] || what="$what${what:+, }review"
    left="$left${left:+, }#${pr_n[i]} ($what)"
  done
  [ -n "$left" ] || exit 0

  t=$(now)
  if [ "$t" -ge "$deadline" ]; then
    for ((i = 0; i < count; i++)); do
      [ "${settled[i]}" = yes ] || out pending "$(line_for "$i")"
    done
    exit 0
  fi
  out status "$(clock "$t")" "pending: $left"
  sleep "$interval"
done
