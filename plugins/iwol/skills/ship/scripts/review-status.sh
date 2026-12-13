#!/usr/bin/env bash
# review-status.sh: read where a PR's review round stands, once or until the round ends.
# Read-only.
#
# Usage:
#   bash review-status.sh --bot <login> --since <round start> [options] <PR>
#
# Two modes:
#   (default)  for the shared review workflow: sorts the bot's comments and the review's checks
#              by that workflow's own wording and says how the round stands.
#   --raw      for any other reviewer: lists the bot's comments (with their text), inline
#              comments, reviews and reactions, and the head's checks, for the round, without
#              sorting them; the session reads them against the config's Review lines.
#
#   --bot <login>        the reviewer's REST login, from the config's Reviewer: line (<app>[bot])
#   --since <time>       when the round started, as `date -u +%Y-%m-%dT%H:%M:%SZ` printed it.
#                        Only the bot's activity and the review's checks after it count.
#   --request <id>       the id of the comment that requested the round: the number after
#                        #issuecomment- in the URL `gh pr comment` printed
#   --marker <text>      the text on a summary's head line before the SHA (default
#                        "Reviewed head: "). With --raw, also makes it print `rounds`.
#   --picker             the stub has a picker job, so a request still without its in-progress
#                        sign (👀) after --no-sign-after minutes ends the round
#   --request-runs <stub file>
#                        the stub also has the run-name: that names each run after its comment:
#                        look the request's own run up instead (implies --picker)
#   --no-sign-after <n>  minutes a request may go without its 👀 (default 5)
#   --checks <regex>     the review's own check names (default: the shared review workflow's, v2
#                        and v1; `Reviewer / checks` is left out, since the review still runs).
#                        With --raw it narrows the checks listed, which are otherwise all of them.
#   --bodies             also print each listed comment's full text, as `body` lines after it
#   --wait               poll until the round ends: every 30 s for the round's first 6 minutes,
#                        then every 90 s, up to --timeout minutes after the round started. A read
#                        that fails mid-wait is retried; three failed passes in a row stop it.
#   --timeout <n>        minutes (default 20)
#   --newer-than <time>  with --raw: only activity after this time ends a wait (default --since)
#
# Output, tab-separated, one fact per line:
#   pr           <state> <head SHA>
#   rounds       <the bot's comments that hold the marker, all rounds, partial ones included>
#   summary      <comment id> <created_at> <reviewed SHA or -> on-head|older-head|unknown-head <kind>
#   finding      <comment id> <path>:<line>     (the bot's inline comments since the round started)
#   notice       <comment id> <created_at> request-failed|didnt-finish|withheld|other <first line>
#   check        <name> <bucket> <completedAt> <link>   (the review's checks on the head)
#   request      <comment id> <created_at> <requester> eyes|no-eyes <url>
#   request-run  <run id> <status> <conclusion> <url>, or `request-run none`
#   body         <one line of the comment above>        (--bodies, and always with --raw)
#   --raw only:
#   comment      <comment id> <created_at> <url>        (the bot's PR comments since the start)
#   review       <review id> <submitted_at> <state> <commit SHA>
#   reaction     request|pr <content> <created_at>      (the bot's, on the request or the PR)
#   round        how the round stands, always the last line:
#     summary on-head <kind>   over, for the head; <kind> is clean, findings, partial or unknown
#                              (unknown: read the summary, as for an older summary with no
#                              heading, whose own words may say it was partial)
#     summary older-head       over, but the head moved while it ran, so it doesn't cover the head
#     summary unknown-head <kind>   over, but no SHA could be read after the marker: read it
#     request-failed | didnt-finish | withheld    the bot's notice ended it
#     check-failed <name>      a review check failed or was cancelled after the round started (a
#                              failed request check counts only while a review check is skipped)
#     request-run-failed <conclusion>      the request's own run failed, was cancelled or timed out
#     request-run-stop <conclusion|none>   it ended any other way, or no run matches the request
#     no-sign                  the request has had no 👀 for --no-sign-after minutes (--picker)
#     activity                 --raw: the bot did something after --newer-than; read it
#     closed <state>           no signal yet, and the PR was merged or closed
#     pending                  still reviewing
#     timeout                  --wait only: still pending --timeout minutes after the round started
# When several signals came since the round started, the latest decides, except that a withheld
# notice outranks the failed review check that comes with it.
#
# Without --raw, summaries and notices are sorted by the shared review workflow's wording (v2, v1
# and older replies). A summary is the bot's comment with a line that starts with the marker
# (after any spaces, backticks, `*`, `_` or `>`); its SHA is the first
# full SHA after the marker, backticked or not, or else a 7- to 39-character one that the head
# starts with. It's clean when it starts `### No issues found`, and partial when a line starts
# `Partial review:`. Exit status: 0 once the reads worked, whatever the round's state; non-zero,
# with a one-line reason, on bad arguments or a failed read.
set -euo pipefail

die() {
  printf 'review-status.sh: %s\n' "$*" >&2
  exit 1
}

usage() {
  sed -n '2,/^set -euo pipefail$/p' "$0" | sed '$d' | sed 's/^# \{0,1\}//'
}

# $1 as a JSON string literal, for a jq program.
jq_string() {
  local s=$1 bs="\\" dq='"'
  s=${s//"$bs"/"$bs$bs"}
  s=${s//"$dq"/"$bs$dq"}
  printf '"%s"' "$s"
}

to_epoch() {
  date -u -j -f '%Y-%m-%dT%H:%M:%SZ' "$1" +%s 2>/dev/null || date -u -d "$1" +%s
}

is_number() {
  case "$1" in ''|*[!0-9]*) return 1 ;; esac
}

is_time() {
  printf '%s\n' "$1" | grep -E '^[0-9]{4}-[0-9]{2}-[0-9]{2}T[0-9]{2}:[0-9]{2}:[0-9]{2}Z$' >/dev/null
}

tab=$(printf '\t')
bot=""
since=""
request=""
marker="Reviewed head: "
marker_given=no
picker=no
request_runs=""
no_sign_after=5
default_checks='^(Reviewer / (Claude|Codex|Antigravity|request)|Runner / .+|Claude / (review|request))$'
checks_re=""
wait=no
timeout=20
raw=no
bodies=no
newer_than=""
pr=""

while [ $# -gt 0 ]; do
  case "$1" in
    --bot) [ $# -ge 2 ] || die "--bot needs a value"; bot=$2; shift 2 ;;
    --since) [ $# -ge 2 ] || die "--since needs a value"; since=$2; shift 2 ;;
    --request) [ $# -ge 2 ] || die "--request needs a value"; request=$2; shift 2 ;;
    --marker) [ $# -ge 2 ] || die "--marker needs a value"; marker=$2; marker_given=yes; shift 2 ;;
    --picker) picker=yes; shift ;;
    --request-runs) [ $# -ge 2 ] || die "--request-runs needs the stub file"; request_runs=$2; picker=yes; shift 2 ;;
    --no-sign-after) [ $# -ge 2 ] || die "--no-sign-after needs a value"; no_sign_after=$2; shift 2 ;;
    --checks) [ $# -ge 2 ] || die "--checks needs a value"; checks_re=$2; shift 2 ;;
    --wait) wait=yes; shift ;;
    --timeout) [ $# -ge 2 ] || die "--timeout needs a value"; timeout=$2; shift 2 ;;
    --raw) raw=yes; shift ;;
    --bodies) bodies=yes; shift ;;
    --newer-than) [ $# -ge 2 ] || die "--newer-than needs a value"; newer_than=$2; shift 2 ;;
    -h|--help) usage; exit 0 ;;
    -*) die "unknown option $1 (see --help)" ;;
    *) [ -z "$pr" ] || die "one PR only (got $pr and $1)"; pr=$1; shift ;;
  esac
done

is_number "$pr" || die "name the PR by its number (see --help)"
[ -n "$bot" ] || die "--bot needs the reviewer's login from the config's Reviewer: line"
is_time "$since" ||
  die "--since needs the time in GitHub's format, as date -u +%Y-%m-%dT%H:%M:%SZ prints it, not '$since'"
[ -z "$request" ] || is_number "$request" || die "--request takes the request comment's numeric id, not '$request'"
[ -n "$marker" ] || die "--marker can't be empty"
is_number "$no_sign_after" || die "--no-sign-after takes whole minutes"
is_number "$timeout" || die "--timeout takes whole minutes"
[ -n "$newer_than" ] || newer_than=$since
is_time "$newer_than" || die "--newer-than needs the time in GitHub's format, not '$newer_than'"
[ "$raw" = yes ] || [ "$newer_than" = "$since" ] || die "--newer-than is for --raw"
since_epoch=$(to_epoch "$since") || die "couldn't read --since $since as a time"
[ "$raw" = yes ] || [ -n "$checks_re" ] || checks_re=$default_checks
[ "$raw" = no ] || bodies=yes

tmpdir=${TMPDIR:-/tmp}
errfile=$(mktemp "${tmpdir%/}/review-status.XXXXXX")
whyfile=$(mktemp "${tmpdir%/}/review-status-why.XXXXXX")
trap 'rm -f "$errfile" "$whyfile"' EXIT

# Run a gh read. On failure, note gh's own first line in $whyfile and return non-zero, so the
# caller can stop, or, mid-wait, try again. gh prints hints on stderr, so stderr never mixes with
# what's read.
gh_read() {
  if ! "$@" 2>"$errfile"; then
    printf 'gh %s %s failed: %s\n' "${2:-}" "${3:-}" "$(head -n 1 "$errfile")" >"$whyfile"
    return 1
  fi
}

defs="def bot: $(jq_string "$bot"); def marker: $(jq_string "$marker"); def since: $(jq_string "$since");"
defs="$defs def bodies: $([ "$bodies" = yes ] && echo true || echo false);"
# shellcheck disable=SC2016 # the $names are jq's own variables
defs=$defs'
def lines: (.body // "") | gsub("\r"; "") | split("\n");
def body_out: if bodies then (lines[] | "body\t" + gsub("\t"; "    ")) else empty end;
def marker_lines: [lines[] | select(sub("^[\\s*_>`]+"; "") | startswith(marker))];'

# --paginate applies the program to each page on its own, so it only ever selects items; counting
# happens here in the shell. A `@` line is the item's time, for the shell only.
# shellcheck disable=SC2016 # the $names are jq's own variables
comments_jq=$defs'
def first_line: (lines | map(select(test("\\S"))) | .[0] // "") | gsub("\t"; " ");
.[] | select(.user.login == bot)
| (if .created_at > since then "new" else "old" end) as $age
| (marker_lines | last) as $m
| if $m != null then
    ($m | split(marker) | last | ascii_downcase) as $rest
    | ((($rest | capture("(?<s>[0-9a-f]{40})") | .s)
        // ($rest | capture("(?:^|[^0-9a-z])(?<s>[0-9a-f]{7,39})(?:$|[^0-9a-z])") | .s)
        // "-")) as $sha
    | (if ([lines[] | sub("^\\s+"; "") | select(startswith("Partial review:"))] | length) > 0 then "partial"
       elif (first_line | startswith("### No issues found")) then "clean"
       elif (first_line | test("^### [0-9]+ issues? found") or startswith("- ")) then "findings"
       else "unknown" end) as $kind
    | "\($age)\tsummary\t\(.id)\t\(.created_at)\t\($sha)\t\($kind)",
      (if $age == "new" then body_out else empty end)
  else
    first_line as $f
    | (if ($f | test("^(Claude )?[Rr]eview request failed:")) then "request-failed"
       elif ($f | test("^(Claude )?[Rr]eview didn.t finish")) then "didnt-finish"
       elif ($f | startswith("Review output withheld:")) then "withheld"
       else "other" end) as $kind
    | "\($age)\tnotice\t\(.id)\t\(.created_at)\t\($kind)\t\(if $f == "" then "-" else $f[0:120] end)",
      (if $age == "new" then body_out else empty end)
  end'

# shellcheck disable=SC2016 # the $names are jq's own variables
raw_comments_jq=$defs'
.[] | select(.user.login == bot)
| (if .created_at > since then "new" else "old" end) as $age
| "\($age)\tcomment\t\(.id)\t\(.created_at)\t\(.html_url)\t\(if (marker_lines | length) > 0 then "marked" else "-" end)",
  (if $age == "new" then body_out else empty end)'

inline_jq=$defs'
.[] | select(.user.login == bot and .in_reply_to_id == null and .created_at > since)
| "@\t\(.created_at)", "finding\t\(.id)\t\(.path):\(.line // .original_line // "-")", body_out'

reviews_jq=$defs'
.[] | select(.user.login == bot and (.submitted_at // "") > since)
| "@\t\(.submitted_at)", "review\t\(.id)\t\(.submitted_at)\t\(.state)\t\(.commit_id // "-")", body_out'

checks_jq='.[] | "\(.name)\t\(.bucket)\t\(if (.completedAt // "") == "" then "-" else .completedAt end)\t\(if (.link // "") == "" then "-" else .link end)"'

eyes_jq=$defs'
.[] | select(.content == "eyes" and .user.login == bot) | .created_at'

reactions_jq=$defs'
.[] | select(.user.login == bot) | "\(.content)\t\(.created_at)"'

# The head's checks, all of them: `<name> <bucket> <completedAt> <link>` lines. gh pr checks exits
# non-zero while checks fail or are pending, so it's judged by its stderr instead.
read_checks() {
  local all
  all=$(gh pr checks "$pr" --json name,bucket,completedAt,link --jq "$checks_jq" 2>"$errfile") || true
  if [ -z "$all" ] && [ -s "$errfile" ] && ! grep -q 'no checks reported' "$errfile"; then
    printf 'gh pr checks %s failed: %s\n' "$pr" "$(head -n 1 "$errfile")" >"$whyfile"
    return 1
  fi
  printf '%s\n' "$all"
}

# The request comment's own line, and the bot's 👀 on it.
read_request() {
  local req_line eyes_out
  req_line=$(gh_read gh api "repos/{owner}/{repo}/issues/comments/$request" \
    --jq '"\(.created_at)\t\(.user.login)\t\(.html_url)"') || return 1
  IFS="$tab" read -r req_time requester req_url <<EOF
$req_line
EOF
  eyes_out=$(gh_read gh api --paginate "repos/{owner}/{repo}/issues/comments/$request/reactions?per_page=100" \
    --jq "$eyes_jq") || return 1
  eyes=$eyes_out
  out="$out
request${tab}${request}${tab}${req_time}${tab}${requester}${tab}$([ -n "$eyes" ] && echo eyes || echo no-eyes)${tab}${req_url}"
}

# Sort the shared review workflow's comments and checks into facts and a round state.
read_sorted() {
  local comments inline checks line kind cid ctime f4 f5 events withheld latest age printing skipped_job skipped
  local pr_line
  pr_line=$(gh_read gh pr view "$pr" --json state,headRefOid --jq '"\(.state)\t\(.headRefOid)"') || return 1
  pr_state=${pr_line%%"$tab"*}
  head=${pr_line#*"$tab"}
  out="pr${tab}${pr_state}${tab}${head}"

  comments=$(gh_read gh api --paginate "repos/{owner}/{repo}/issues/$pr/comments?per_page=100" --jq "$comments_jq") || return 1
  rounds=$(printf '%s\n' "$comments" | grep -c "^[a-z]*${tab}summary${tab}" || true)
  out="$out
rounds${tab}${rounds}"

  events=""
  withheld=no
  printing=no
  while IFS= read -r line; do
    [ -n "$line" ] || continue
    case "$line" in
      "body${tab}"*) [ "$printing" = no ] || out="$out
$line"; continue ;;
      "new${tab}"*) printing=yes ;;
      *) printing=no; continue ;;
    esac
    line=${line#new"$tab"}
    # A summary's f4 is the SHA it reviewed and f5 its kind; a notice's f4 is its kind and f5
    # its first line.
    IFS="$tab" read -r kind cid ctime f4 f5 <<EOF
$line
EOF
    if [ "$kind" = summary ]; then
      if [ "$f4" = - ]; then age=unknown-head
      elif [ "$f4" = "$head" ]; then age=on-head
      elif [ "${#f4}" -lt 40 ] && case "$head" in "$f4"*) true ;; *) false ;; esac; then age=on-head
      else age=older-head
      fi
      out="$out
summary${tab}${cid}${tab}${ctime}${tab}${f4}${tab}${age}${tab}${f5}"
      if [ "$age" = older-head ]; then
        events="$events
${ctime}${tab}summary${tab}older-head"
      else
        events="$events
${ctime}${tab}summary${tab}${age}${tab}${f5}"
      fi
    else
      out="$out
notice${tab}${cid}${tab}${ctime}${tab}${f4}${tab}${f5}"
      case "$f4" in
        request-failed|didnt-finish) events="$events
${ctime}${tab}${f4}" ;;
        withheld) withheld=yes; events="$events
${ctime}${tab}withheld" ;;
      esac
    fi
  done <<EOF
$comments
EOF

  inline=$(gh_read gh api --paginate "repos/{owner}/{repo}/pulls/$pr/comments?per_page=100" --jq "$inline_jq") || return 1
  inline=$(printf '%s\n' "$inline" | grep -v "^@${tab}" || true)
  [ -z "$inline" ] || out="$out
$inline"

  checks=$(read_checks) || return 1
  # A failed `<job> / request` check means the automatic review failed only while a review check
  # of the same job (`<job> / Claude`, or `<job> / review` on v1) is skipped. The skipped review
  # job can show under its unexpanded name, so any skipped `<job> / …` check other than its
  # request, checks and report-failure jobs counts. The job is whatever the stub names it.
  skipped=""
  while IFS="$tab" read -r kind f4 ctime _; do
    [ "$f4" = skipping ] || continue
    case "$kind" in
      */\ request|*/\ checks|*/\ report-failure) ;;
      *) skipped="$skipped
$kind" ;;
    esac
  done <<EOF
$checks
EOF
  while IFS= read -r line; do
    [ -n "$line" ] || continue
    IFS="$tab" read -r kind f4 ctime _ <<EOF
$line
EOF
    printf '%s\n' "$kind" | grep -E "$checks_re" >/dev/null || continue
    out="$out
check${tab}${line}"
    case "$f4" in
      fail|cancel)
        case "$kind" in
          */\ request)
            skipped_job=no
            while IFS= read -r f5; do
              case "$f5" in "${kind% / request} / "*) skipped_job=yes ;; esac
            done <<EOF
$skipped
EOF
            [ "$skipped_job" = yes ] || continue ;;
        esac
        if [ "$ctime" != - ] && [[ "$ctime" > "$since" ]] && [ "$withheld" = no ]; then
          events="$events
${ctime}${tab}check-failed${tab}${kind}"
        fi ;;
    esac
  done <<EOF
$checks
EOF

  req_time=""
  requester=""
  eyes=""
  if [ -n "$request" ]; then
    read_request || return 1
  fi

  latest=$(printf '%s\n' "$events" | grep -v '^$' | sort -t "$tab" -k1,1 | tail -n 1 || true)
  if [ -n "$latest" ]; then
    round=${latest#*"$tab"}
    return 0
  fi
  if [ "$pr_state" != OPEN ]; then
    round="closed${tab}${pr_state}"
    return 0
  fi

  round="pending"
  if [ -n "$request" ] && [ -z "$eyes" ] && [ "$picker" = yes ]; then
    local now req_epoch run_jq run_line run_status run_conclusion
    now=$(date -u +%s)
    req_epoch=$(to_epoch "$req_time") || die "couldn't read the request's time $req_time"
    if [ $((now - req_epoch)) -ge $((no_sign_after * 60)) ]; then
      if [ -n "$request_runs" ]; then
        run_jq="def suffix: $(jq_string "(comment $request)");"'
[.[] | select(.displayTitle | endswith(suffix))] | .[0]
| if . == null then "none"
  else "\(.databaseId)\t\(.status)\t\(if (.conclusion // "") == "" then "-" else .conclusion end)\t\(.url)" end'
        run_line=$(gh_read gh run list --workflow "$request_runs" --event issue_comment --user "$requester" \
          --created ">=$req_time" --limit 100 --json databaseId,status,conclusion,displayTitle,url --jq "$run_jq") || return 1
        out="$out
request-run${tab}${run_line}"
        if [ "$run_line" = none ]; then
          round="request-run-stop${tab}none"
        else
          IFS="$tab" read -r _ run_status run_conclusion _ <<EOF
$run_line
EOF
          if [ "$run_status" = completed ]; then
            case "$run_conclusion" in
              failure|cancelled|timed_out) round="request-run-failed${tab}${run_conclusion}" ;;
              *) round="request-run-stop${tab}${run_conclusion}" ;;
            esac
          fi
        fi
      else
        round="no-sign"
      fi
    fi
  fi
}

# List the bot's activity for the round without sorting it, for a reviewer whose signals only the
# config describes.
read_raw() {
  local pr_line comments inline reviews checks reactions line kind f4 ctime printing newest
  pr_line=$(gh_read gh pr view "$pr" --json state,headRefOid --jq '"\(.state)\t\(.headRefOid)"') || return 1
  pr_state=${pr_line%%"$tab"*}
  head=${pr_line#*"$tab"}
  out="pr${tab}${pr_state}${tab}${head}"
  newest=""

  comments=$(gh_read gh api --paginate "repos/{owner}/{repo}/issues/$pr/comments?per_page=100" --jq "$raw_comments_jq") || return 1
  if [ "$marker_given" = yes ]; then
    out="$out
rounds${tab}$(printf '%s\n' "$comments" | grep -c "${tab}marked\$" || true)"
  fi
  printing=no
  while IFS= read -r line; do
    [ -n "$line" ] || continue
    case "$line" in
      "body${tab}"*) [ "$printing" = no ] || out="$out
$line"; continue ;;
      "new${tab}"*) printing=yes ;;
      *) printing=no; continue ;;
    esac
    line=${line#new"$tab"}
    IFS="$tab" read -r kind f4 ctime _ <<EOF
$line
EOF
    out="$out
${line%"$tab"*}"
    if [[ "$ctime" > "$newest" ]]; then newest=$ctime; fi
  done <<EOF
$comments
EOF

  inline=$(gh_read gh api --paginate "repos/{owner}/{repo}/pulls/$pr/comments?per_page=100" --jq "$inline_jq") || return 1
  reviews=$(gh_read gh api --paginate "repos/{owner}/{repo}/pulls/$pr/reviews?per_page=100" --jq "$reviews_jq") || return 1
  while IFS= read -r line; do
    [ -n "$line" ] || continue
    case "$line" in
      "@${tab}"*) ctime=${line#@"$tab"}; if [[ "$ctime" > "$newest" ]]; then newest=$ctime; fi ;;
      *) out="$out
$line" ;;
    esac
  done <<EOF
$inline
$reviews
EOF

  reactions=$(gh_read gh api --paginate "repos/{owner}/{repo}/issues/$pr/reactions?per_page=100" --jq "$reactions_jq") || return 1
  while IFS= read -r line; do
    [ -z "$line" ] || out="$out
reaction${tab}pr${tab}${line}"
  done <<EOF
$reactions
EOF
  req_time=""
  requester=""
  if [ -n "$request" ]; then
    reactions=$(gh_read gh api --paginate "repos/{owner}/{repo}/issues/comments/$request/reactions?per_page=100" --jq "$reactions_jq") || return 1
    while IFS= read -r line; do
      [ -z "$line" ] || out="$out
reaction${tab}request${tab}${line}"
    done <<EOF
$reactions
EOF
    read_request || return 1
  fi

  checks=$(read_checks) || return 1
  while IFS= read -r line; do
    [ -n "$line" ] || continue
    IFS="$tab" read -r kind f4 ctime _ <<EOF
$line
EOF
    if [ -n "$checks_re" ]; then
      printf '%s\n' "$kind" | grep -E "$checks_re" >/dev/null || continue
      # Only the review's own checks, when named, can end a wait.
      if [ "$f4" != pending ] && [ "$ctime" != - ] && [[ "$ctime" > "$newest" ]]; then newest=$ctime; fi
    fi
    out="$out
check${tab}${line}"
  done <<EOF
$checks
EOF

  if [ -n "$newest" ] && [[ "$newest" > "$newer_than" ]]; then
    round="activity"
  elif [ "$pr_state" != OPEN ]; then
    round="closed${tab}${pr_state}"
  else
    round="pending"
  fi
}

read_once() {
  out=""
  round=""
  if [ "$raw" = yes ]; then read_raw; else read_sorted; fi
}

deadline=$((since_epoch + timeout * 60))
failed_passes=0
while :; do
  if read_once; then
    failed_passes=0
  else
    [ "$wait" = yes ] || die "$(cat "$whyfile")"
    failed_passes=$((failed_passes + 1))
    [ "$failed_passes" -lt 3 ] || die "three reads in a row failed, the last with: $(cat "$whyfile")"
    printf 'review-status.sh: a read failed, trying again: %s\n' "$(cat "$whyfile")" >&2
    round="pending"
  fi
  if [ "$wait" = no ] || [ "$round" != pending ]; then
    break
  fi
  now=$(date -u +%s)
  if [ "$now" -ge "$deadline" ] && [ "$failed_passes" -eq 0 ]; then
    round="timeout"
    break
  fi
  printf 'review-status.sh: %s PR #%s still pending\n' "$(date -u +%H:%M:%S)" "$pr" >&2
  if [ "$now" -lt $((since_epoch + 360)) ]; then
    sleep 30
  else
    sleep 90
  fi
done

printf '%s\n' "$out"
printf 'round%s%s\n' "$tab" "$round"
