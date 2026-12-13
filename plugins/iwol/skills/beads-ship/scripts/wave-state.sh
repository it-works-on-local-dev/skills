#!/usr/bin/env bash
# wave-state.sh: read everything Step 1 of /iwol:beads-ship needs about one wave, once, and
# print it as plain lines. Read-only: it changes nothing in bd, git or GitHub, and it doesn't
# fetch, so run `git fetch origin --prune` just before it.
#
# Usage:
#   bash wave-state.sh [options] <sub-epic-id>
#   bash wave-state.sh [options] --pr <PR>     one PR's GitHub state, in any state, as below
#   bash wave-state.sh --bd-only <sub-epic-id> only the lines from bd: quick, and enough to
#                                              read the re-test list again
#
# Run it from the wave's worktree: the git lines describe the checkout it runs in. The full
# read needs python3, for bd's JSON; --pr doesn't.
#
# Options, from the repository's .claude/iwol-config.md:
#   --base <branch>        the base branch (Git and GitHub section's `Base branch:`; default main)
#   --bot <login>          the reviewer's REST login (Reviewer: line). Leave it out under
#                          `Reviewer: none`: no review is read, and no request is looked for.
#   --raw                  the reviewer isn't the shared review workflow: review-status.sh runs
#                          with --raw, and the bot's comments are all listed as `outside`
#   --marker <text>        what starts a summary's head line (default "Reviewed head: "). With
#                          --raw, pass it only when the reviewer's summaries have such a line:
#                          it's what `rounds` counts. Without it, --raw prints `bot-comment` and
#                          `bot-review` lines to count rounds from.
#   --picker, --request-runs <stub file>, --checks <regex>
#                          passed to review-status.sh, as ship/review-loop.md says
#   --request-prefix <s>   what starts a review request comment (default "/review")
#   --every-push           the reviewer reviews every push by itself: a round starts when the
#                          head was pushed, and no request is ever needed
#   --no-ci                `CI: none`: read no checks
#   --workflow <file>      the CI section's workflow file, such as ci.yml (needed with --gating)
#   --gating <job>         a gating job the CI section names; repeat for each. Adds a `ci` line
#   --once-per-wave <path> a generated file the config ships once per wave; repeat for each.
#                          Adds the refresh and one-bead-wave lines
#   --deferred-from-pr     also read the epic's other waves' beads for `Deferred from PR #<n>
#                          review:` comments naming this wave's PRs (slower: one bd read a bead)
#
# Output, tab-separated, one fact per line. From bd:
#   sub-epic       <id> <status> <title>
#   epic           <id> <title>
#   ship-sessions  <how many `Ship session` comments the sub-epic has>
#   test-plan      <created_at> <comment id> <groups>, or `test-plan none`
#   step           <step> <bead, bead, …> <the step's line as a Finding's Re-test: line
#                  takes it: without its bead list and result>
#   group-left     <g> <title>        a group whose every step is still `not run`
#   retest         <step> <why> <current result>
#                  why: needed-after:<sha>, blocked or not-run; current result: pass,
#                  fail:<finding id>, blocked or not-run, as state-formats.md's `A step's
#                  current result` says (a later manual-test Finding on one of the step's beads)
#   bead           <id> <status> <task kind> <PR ref or -> <title>
#   file           <bead> <path> own|deleted|generated     (from its Files: comments)
#   shared-file    <path> <bead> <bead> …   a non-generated file two unmerged beads list
#   finding        <bead> <finding id> <cause|-> <source> <summary>   open findings only;
#                  `cause` when a Cause for comment names it
#   deferred       <bead> <finding id> <to> later|this-wave <reason>   findings deferred to
#                  another bead: a later wave's, or one of this wave's (a repair bead)
#   deferred-from-pr <later bead> <PR> <first line>   with --deferred-from-pr: a triage item
#                  deferred straight from this wave's PR to a bead in another wave
#   waits-for      <bead> <named bead> merged:<sha>|unmerged
#   needs-outside  <bead> <the comment's first line>
#   blocked-note   <bead> <comment id> <first line>   a blocked bead's latest comment that has
#                  none of the state formats' prefixes, or `- -` when there is none
#   merged         <bead> <PR> <sha>       its latest Merged in PR comment
#   retried        <bead|sub-epic> <PR> <head sha> <created_at>   Review retried comments
#   refresh        pr <PR> | merged <PR> <sha> | not-needed <sha>   the sub-epic's latest of each
# From git, in the checkout it runs in:
#   checkout       <top folder> <branch or HEAD> <tracked changes> <untracked files>
#   wave-branch    <name> <commits not on origin/<base>>, or `wave-branch none`
#   wave-worktree  <path>, or `wave-worktree none`
#   branch         wave|<bead>|refresh <name> local|remote|both   the wave's branches still
#                  here, or on GitHub (read live with git ls-remote)
#   worktree       <path> <branch>          worktrees on the wave's branches
# From GitHub, per bead PR and for the refresh PR:
#   pr             <bead|refresh> <PR> <state> <head> <mergeable> <branch> <createdAt>
#   pr-unrecorded  <bead> <PR> <state> <branch>   found on its branch, no PR ref: record it
#   merged-unrecorded <bead|refresh> <PR> <merge sha>   merged, no Merged in PR comment
#   closed-unmerged <bead|refresh> <PR>
#   no-pr          <bead>                  changed files, no PR anywhere
#   missing-change <bead> <PR> <path>      the wave branch differs from origin/<branch> there
#   hunk-check     <bead> <PR> <path>      a file split by hunk: compare its hunks by hand
#   stale-generated <bead> <PR> <path> <other bead>   the PR carries this generated file (its
#                  branch changes it), the other bead's merge changed it too, and the branch
#                  doesn't have that merge
#   waits-unsynced <bead> <PR> <named bead>    the named bead merged, this branch lacks it
# Per open PR (and for --pr):
#   pushed         <PR> <time> committed|force-push   the latest of the head commit's date
#                  and the PR's last force-push: the start of the 10-minute CI clock
#   check          <PR> <name> <state> <bucket> <link>     CI on the head (not with --no-ci)
#   ci             <PR> <value> [<detail>]   with --gating: passed, failed, queued, pending
#                  (detail not-started: no run yet, under 10 minutes after the push), or none
#                  (no gating job listed 10 minutes after the push, and no run of the workflow
#                  for the head: the workflow skipped the PR). With a gating job unlisted, a
#                  finished run gives its conclusion: passed for success, failed otherwise.
#   thread         <PR> <thread id> <comment id> resolved|unresolved replied|no-reply <author>
#                  <path:line> <url>      threads unresolved, or whose last comment isn't a
#                  footer-signed outcome reply
#   outside        <PR> comment|review|summary|bot <id> <author> <created_at> <url> <first line>
#                  feedback outside threads with no later footer-signed comment linking it.
#                  Judge each. The shared review workflow's summaries are listed only when
#                  they name more findings than the inline comments the bot posted with them
#                  (`summary`, with the count); with --raw every bot comment is (`bot`).
#   request        <PR> <comment id> <created_at>, or `request <PR> none`: the latest request
#   round-start    <PR> <time> opened|ready|request|pushed
#   review         <PR> <a line of review-status.sh>   its rounds, summary, notice, request,
#                  request-run and round lines; with --raw also its comment, body, finding,
#                  review, reaction and check lines (with --bot)
#   bot-comment    <PR> <id> <created_at> <first line>   with --raw and no --marker: every
#   bot-review     <PR> <id> <submitted_at> <state> <commit>   comment and review of the bot's,
#                  all rounds, to count rounds from as the Counting review rounds signal says
#   needs-request  <PR> yes|no|read <why>   whether the head changed after the round's review
#                  started, by commits: yes when the round's latest summary (with --raw, the
#                  bot's latest GitHub review) names an older head, or, with no review since the
#                  round started under --raw, when the head was committed after the round
#                  started; read when the summary's head couldn't be read. A summary on the
#                  head, or a round still running, is no; so is every PR under --every-push.
#   read-failed    <PR> <reason>      a read for this PR failed; the other PRs were still read
#   refresh-unsynced <PR> <bead>      the open refresh PR's branch lacks that bead's merge
# With --once-per-wave:
#   one-bead-wave  yes|no                  exactly one bead changed files
#   refresh-unrecorded <PR> <merge sha>    a one-bead wave's merge changed those files and
#                                          no Refresh merged in PR comment names it
#   refresh-done   yes|no|after-record     after-record: done once the merged-unrecorded and
#                                          refresh-unrecorded lines above are recorded
#
# Exit status: 0 once the reads finished, even with `read-failed` lines; non-zero, with a
# one-line reason, on bad arguments or a failed read of bd or git. Needs git, gh (its built-in --jq), bd and python3 (for bd's JSON only);
# runs on bash 3.2.
set -euo pipefail

die() {
  printf 'wave-state.sh: %s\n' "$*" >&2
  exit 1
}

usage() {
  sed -n '2,/^set -euo pipefail$/p' "$0" | sed '$d' | sed 's/^# \{0,1\}//'
}

is_number() {
  case "$1" in ''|*[!0-9]*) return 1 ;; esac
}

to_epoch() {
  date -u -j -f '%Y-%m-%dT%H:%M:%SZ' "$1" +%s 2>/dev/null || date -u -d "$1" +%s
}

tab=$(printf '\t')
here=$(cd "$(dirname "$0")" && pwd)
review_status="$here/../../ship/scripts/review-status.sh"
footer='Addressed by [Claude Code](https://claude.com/claude-code)'

base=main
bd_only=no
deferred_from_pr=no
marker_given=no
bot=""
raw=no
marker="Reviewed head: "
picker=no
request_runs=""
checks_re=""
request_prefix="/review"
every_push=no
no_ci=no
workflow=""
gating=""
once=""
only_pr=""
sub=""

while [ $# -gt 0 ]; do
  case "$1" in
    --base) [ $# -ge 2 ] || die "--base needs a branch"; base=$2; shift 2 ;;
    --bot) [ $# -ge 2 ] || die "--bot needs a value"; bot=$2; shift 2 ;;
    --raw) raw=yes; shift ;;
    --marker) [ $# -ge 2 ] || die "--marker needs a value"; marker=$2; marker_given=yes; shift 2 ;;
    --bd-only) bd_only=yes; shift ;;
    --deferred-from-pr) deferred_from_pr=yes; shift ;;
    --picker) picker=yes; shift ;;
    --request-runs) [ $# -ge 2 ] || die "--request-runs needs the stub file"; request_runs=$2; shift 2 ;;
    --checks) [ $# -ge 2 ] || die "--checks needs a value"; checks_re=$2; shift 2 ;;
    --request-prefix) [ $# -ge 2 ] || die "--request-prefix needs a value"; request_prefix=$2; shift 2 ;;
    --every-push) every_push=yes; shift ;;
    --no-ci) no_ci=yes; shift ;;
    --workflow) [ $# -ge 2 ] || die "--workflow needs a file name"; workflow=$2; shift 2 ;;
    --gating) [ $# -ge 2 ] || die "--gating needs a job name"; gating="$gating$2$tab"; shift 2 ;;
    --once-per-wave) [ $# -ge 2 ] || die "--once-per-wave needs a path"; once="$once$2$tab"; shift 2 ;;
    --pr) [ $# -ge 2 ] || die "--pr needs a PR number"; only_pr=$2; shift 2 ;;
    -h|--help) usage; exit 0 ;;
    -*) die "unknown option $1 (see --help)" ;;
    *) [ -z "$sub" ] || die "one sub-epic only (got $sub and $1)"; sub=$1; shift ;;
  esac
done

if [ -n "$only_pr" ]; then
  is_number "$only_pr" || die "--pr takes a PR number, not '$only_pr'"
  [ -z "$sub" ] || die "give a sub-epic id or --pr, not both"
  [ "$bd_only" = no ] || die "--bd-only reads bd only, so it takes a sub-epic id, not --pr"
else
  [ -n "$sub" ] || die "name the sub-epic, such as acme-v1.6 (see --help)"
fi
[ -z "$gating" ] || [ "$no_ci" = no ] || die "give --gating or --no-ci, not both"
[ -z "$gating" ] || [ -n "$workflow" ] || die "--gating needs --workflow, the CI section's workflow file"
[ -n "$base" ] || die "--base can't be empty"
[ -z "$bot" ] || [ -f "$review_status" ] || die "can't find review-status.sh at $review_status"
[ "$raw" = no ] || [ -n "$bot" ] || die "--raw reads the reviewer's activity, so it needs --bot"
[ "$bd_only" = yes ] || command -v gh >/dev/null 2>&1 || die "gh isn't installed"

tmp=$(mktemp -d "${TMPDIR:-/tmp}/wave-state.XXXXXX")
trap 'rm -rf "$tmp"' EXIT
err="$tmp/err"

# A gh read that must work; on failure stop with gh's own first line.
gh_read() {
  if ! "$@" 2>"$err"; then
    die "$* failed: $(head -n 1 "$err")"
  fi
}

out() {
  local IFS="$tab"
  printf '%s\n' "$*"
}

latest() { # the latest of its arguments that aren't empty or -, as text
  local t best=""
  for t in "$@"; do
    [ -n "$t" ] && [ "$t" != - ] || continue
    if [ -z "$best" ] || [[ "$t" > "$best" ]]; then best=$t; fi
  done
  printf '%s\n' "$best"
}

# ---------------------------------------------------------------------------------------------
# One PR's GitHub state: when its head was pushed, CI, threads, feedback outside threads, the
# request and the review.
# ---------------------------------------------------------------------------------------------
read_pr_activity() {
  local n=$1 head=$2 created=$3 line

  # When the head was pushed, for the CI clock: GitHub records no push time, so take the latest
  # of the commit's own date and a force-push.
  local committed forced pushed pushed_by=committed
  committed=$(gh_read gh api "repos/{owner}/{repo}/commits/$head" --jq .commit.committer.date)
  forced=$(gh_read gh api --paginate "repos/{owner}/{repo}/issues/$n/timeline?per_page=100" \
    --jq '.[] | select(.event == "head_ref_force_pushed") | .created_at' | sort | tail -n 1)
  pushed=$committed
  if [ -n "$forced" ] && [[ "$forced" > "$pushed" ]]; then pushed=$forced; pushed_by=force-push; fi
  out pushed "$n" "$pushed" "$pushed_by"

  # CI on the head. gh pr checks exits non-zero while checks fail or are pending, so judge a
  # failed read by stderr instead.
  if [ "$no_ci" = no ]; then
    local checks
    checks=$(gh pr checks "$n" --json name,state,bucket,link \
      --jq '.[] | "\(.name)\t\(.state)\t\(.bucket)\t\(if (.link // "") == "" then "-" else .link end)"' 2>"$err") || true
    if [ -z "$checks" ] && [ -s "$err" ] && ! grep -q 'no checks reported' "$err"; then
      die "gh pr checks $n failed: $(head -n 1 "$err")"
    fi
    while IFS= read -r line; do
      [ -z "$line" ] || out check "$n" "$line"
    done <<EOF
$checks
EOF
    [ -z "$gating" ] || read_ci "$n" "$head" "$checks" "$(latest "$pushed" "$created")"
  fi

  # Review threads still unresolved, or whose last comment isn't a footer-signed reply.
  local threads
  # shellcheck disable=SC2016 # $owner and the rest are GraphQL variables
  threads=$(gh_read gh api graphql --paginate -F owner='{owner}' -F name='{repo}' -F n="$n" -f query='
query($owner:String!,$name:String!,$n:Int!,$endCursor:String) {
  repository(owner:$owner, name:$name) { pullRequest(number:$n) {
    reviewThreads(first:100, after:$endCursor) {
      pageInfo { hasNextPage endCursor }
      nodes { id isResolved path line originalLine
        first: comments(first:1) { nodes { databaseId url author { login } } }
        last: comments(last:1) { nodes { body } } } } } } }' \
    --jq '.data.repository.pullRequest.reviewThreads.nodes[]
      | ((.last.nodes[0].body // "") | contains("'"$footer"'")) as $replied
      | select((.isResolved | not) or ($replied | not))
      | "\(.id)\t\(.first.nodes[0].databaseId)\t\(if .isResolved then "resolved" else "unresolved" end)\t\(if $replied then "replied" else "no-reply" end)\t\(.first.nodes[0].author.login // "ghost")\t\(.path):\(.line // .originalLine // "-")\t\(.first.nodes[0].url)"')
  while IFS= read -r line; do
    [ -z "$line" ] || out thread "$n" "$line"
  done <<EOF
$threads
EOF

  # Conversation comments and review bodies. Each page is filtered on its own (--paginate runs
  # --jq per page), and the answers are matched here.
  local comments reviews answers
  # shellcheck disable=SC2016 # $b and $first are jq's own variables
  comments=$(gh_read gh api --paginate "repos/{owner}/{repo}/issues/$n/comments?per_page=100" --jq '.[]
    | ((.body // "") | gsub("\r"; "")) as $b
    | ($b | split("\n") | map(select(test("\\S"))) | .[0] // "" | gsub("\t"; " ") | .[0:100]) as $first
    | "\(.id)\t\(.created_at)\t\(.user.login)\t\(.html_url)\t\(if ($b | contains("'"$footer"'")) then "signed" else "plain" end)\t\($first)"')
  # shellcheck disable=SC2016 # $b and $first are jq's own variables
  reviews=$(gh_read gh api --paginate "repos/{owner}/{repo}/pulls/$n/reviews?per_page=100" --jq '.[]
    | select((.body // "") | test("\\S"))
    | ((.body // "") | gsub("\r"; "")) as $b
    | ($b | split("\n") | map(select(test("\\S"))) | .[0] // "" | gsub("\t"; " ") | .[0:100]) as $first
    | "\(.id)\t\(.submitted_at)\t\(.user.login)\t\(.html_url)\t\(if ($b | contains("'"$footer"'")) then "signed" else "plain" end)\t\($first)"')
  # Every id a footer-signed comment links to, with when it was posted.
  # shellcheck disable=SC2016 # $t is jq's own variable
  answers=$(gh_read gh api --paginate "repos/{owner}/{repo}/issues/$n/comments?per_page=100" --jq '.[]
    | select((.body // "") | contains("'"$footer"'"))
    | .created_at as $t
    | (.body | [scan("(?:issuecomment-|pullrequestreview-|discussion_r)([0-9]+)")[0]] | unique[])
    | "\(.)\t\($t)"')

  # The reviewer's inline comments, to tell a summary whose every finding has a thread.
  local inline=""
  if [ -n "$bot" ] && [ "$raw" = no ]; then
    inline=$(gh_read gh api --paginate "repos/{owner}/{repo}/pulls/$n/comments?per_page=100" \
      --jq '.[] | select(.user.login == "'"$bot"'" and .in_reply_to_id == null) | .created_at')
  fi

  local id ctime author url signed first kind req_id="" req_time="" answered aid atime
  local previous="" count threads_in
  while IFS="$tab" read -r id ctime author url signed first; do
    [ -n "$id" ] || continue
    case "$first" in "$request_prefix"*) req_id=$id; req_time=$ctime; continue ;; esac
    kind=comment
    if [ -n "$bot" ] && [ "$author" = "$bot" ] && [ "$raw" = yes ]; then
      kind=bot
    elif [ -n "$bot" ] && [ "$author" = "$bot" ]; then
      # A summary line with no inline comment is still a finding, answered in a PR comment:
      # list a summary only when it names more findings than the inline comments the bot
      # posted since its previous comment. Its notices are review signals, which the review
      # lines report.
      kind=""
      case "$first" in
        "### No issues found"*|"No issues found."*) ;;
        "### "*" found"*|"- "*)
          count=$(printf '%s\n' "$first" | sed -n 's/^### \([0-9][0-9]*\) issues* found.*/\1/p')
          threads_in=$(printf '%s\n' "$inline" | awk -v a="$previous" -v b="$ctime" '$0 != "" && $0 > a && $0 <= b' | wc -l | tr -d ' ')
          if [ -z "$count" ] || [ "$count" -gt "$threads_in" ]; then
            kind=summary
            first="$first ($threads_in inline)"
          fi ;;
      esac
      previous=$ctime
      [ -n "$kind" ] || continue
    fi
    [ "$signed" = plain ] || continue
    answered=no
    while IFS="$tab" read -r aid atime; do
      if [ "$aid" = "$id" ] && [[ "$atime" > "$ctime" ]]; then answered=yes; fi
    done <<EOF
$answers
EOF
    [ "$answered" = yes ] || out outside "$n" "$kind" "$id" "$author" "$ctime" "$url" "$first"
  done <<EOF
$comments
EOF
  while IFS="$tab" read -r id ctime author url signed first; do
    [ -n "$id" ] || continue
    [ "$signed" = plain ] || continue
    answered=no
    while IFS="$tab" read -r aid atime; do
      if [ "$aid" = "$id" ] && [[ "$atime" > "$ctime" ]]; then answered=yes; fi
    done <<EOF
$answers
EOF
    [ "$answered" = yes ] || out outside "$n" review "$id" "$author" "$ctime" "$url" "$first"
  done <<EOF
$reviews
EOF

  [ -n "$bot" ] || return 0

  # The round's start: the latest of the PR's opening, its latest ready_for_review (a draft
  # marked ready, or a toggle on a PR that changes the review workflow), its latest request
  # and, for a reviewer that reviews every push, the head's push.
  if [ -n "$req_id" ]; then out request "$n" "$req_id" "$req_time"; else out request "$n" none; fi
  local ready start=$created source=opened
  ready=$(gh_read gh api --paginate "repos/{owner}/{repo}/issues/$n/events?per_page=100" \
    --jq '.[] | select(.event == "ready_for_review") | .created_at' | sort | tail -n 1)
  if [ -n "$ready" ] && [[ "$ready" > "$start" ]]; then start=$ready; source=ready; fi
  if [ -n "$req_time" ] && [[ "$req_time" > "$start" ]]; then start=$req_time; source=request; fi
  if [ "$every_push" = yes ] && [[ "$pushed" > "$start" ]]; then start=$pushed; source=pushed; fi
  out round-start "$n" "$start" "$source"

  local args
  args=(--bot "$bot" --since "$start")
  [ "$raw" = yes ] && [ "$marker_given" = no ] || args+=(--marker "$marker")
  [ "$raw" = no ] || args+=(--raw)
  [ "$source" != request ] || args+=(--request "$req_id")
  [ "$picker" = no ] || args+=(--picker)
  [ -z "$request_runs" ] || args+=(--request-runs "$request_runs")
  [ -z "$checks_re" ] || args+=(--checks "$checks_re")
  local status
  status=$(bash "$review_status" "${args[@]}" "$n" 2>"$err") ||
    die "review-status.sh on PR #$n failed: $(head -n 1 "$err")"
  while IFS= read -r line; do
    case "$line" in
      rounds"$tab"*|summary"$tab"*|notice"$tab"*|request"$tab"*|request-run"$tab"*|round"$tab"*)
        out review "$n" "$line" ;;
      comment"$tab"*|body"$tab"*|finding"$tab"*|review"$tab"*|reaction"$tab"*|check"$tab"*)
        [ "$raw" = no ] || out review "$n" "$line" ;;
    esac
  done <<EOF
$status
EOF

  # With --raw and no marker, what the session needs to count rounds itself.
  if [ "$raw" = yes ] && [ "$marker_given" = no ]; then
    while IFS="$tab" read -r id ctime author _ _ first; do
      if [ -n "$id" ] && [ "$author" = "$bot" ]; then out bot-comment "$n" "$id" "$ctime" "$first"; fi
    done <<EOF
$comments
EOF
    local bot_reviews
    bot_reviews=$(gh_read gh api --paginate "repos/{owner}/{repo}/pulls/$n/reviews?per_page=100" \
      --jq '.[] | select(.user.login == "'"$bot"'") | "\(.id)\t\(.submitted_at)\t\(.state)\t\(.commit_id)"')
    while IFS= read -r line; do
      [ -z "$line" ] || out bot-review "$n" "$line"
    done <<EOF
$bot_reviews
EOF
  fi

  # Did the head change after the round's review started? Compare commits, not clocks: the
  # head the round's latest summary (or, under --raw, the bot's latest review) names.
  local round need=no why=-
  round=$(grep "^round$tab" <<<"$status" | cut -f 2- || true)
  if [ "$every_push" = yes ]; then
    why=every-push
  elif [ "$raw" = no ]; then
    case "$round" in
      "summary${tab}older-head"*) need=yes; why=summary-older-head ;;
      "summary${tab}unknown-head"*) need="read"; why="summary-unknown-head" ;;
    esac
  else
    local reviewed
    reviewed=$(awk -F "$tab" '$1 == "review" { c = $5 } END { print c }' <<<"$status")
    if [ -n "$reviewed" ] && [ "$reviewed" != "$head" ]; then
      need=yes; why=review-older-head
    elif [ -z "$reviewed" ] && [[ "$committed" > "$start" ]]; then
      need="yes"; why="committed-after-start"
    fi
  fi
  out needs-request "$n" "$need" "$why"
}

# The `ci` line for one PR, from its checks and, when a gating job isn't listed, the
# workflow's run for the head.
read_ci() {
  local n=$1 head=$2 checks=$3 since_push=$4
  local job cname state bucket rest=$gating listed=0 total=0 failed=no pending=no queued=no found run
  while [ -n "$rest" ]; do
    job=${rest%%"$tab"*}
    rest=${rest#*"$tab"}
    total=$((total + 1))
    found=no
    while IFS="$tab" read -r cname state bucket _; do
      [ "$cname" = "$job" ] || continue
      found=yes
      case "$bucket" in
        fail|cancel) failed=yes ;;
        pending) pending=yes; if [ "$state" = QUEUED ]; then queued=yes; fi ;;
      esac
    done <<EOF
$checks
EOF
    [ "$found" = no ] || listed=$((listed + 1))
  done
  if [ "$failed" = yes ]; then out ci "$n" failed; return 0; fi
  if [ "$queued" = yes ]; then out ci "$n" queued; return 0; fi
  if [ "$pending" = yes ]; then out ci "$n" pending; return 0; fi
  if [ "$listed" -eq "$total" ]; then out ci "$n" passed; return 0; fi
  # A gating job isn't listed: is a run of the workflow for this head going, done or absent?
  run=$(gh_read gh run list --workflow "$workflow" --commit "$head" --limit 1 --json status,conclusion \
    --jq '.[0] | select(. != null) | "\(.status)\t\(.conclusion // "-")"')
  case "$run" in
    completed"$tab"success) out ci "$n" passed "run:success" ;;
    completed"$tab"*) out ci "$n" failed "run:${run#*"$tab"}" ;;
    ?*) out ci "$n" pending "run:${run%%"$tab"*}" ;;
    *)
      if [ "$listed" -eq 0 ] && [ "$(date -u +%s)" -ge $(($(to_epoch "$since_push") + 600)) ]; then
        out ci "$n" none skipped
      else
        out ci "$n" pending not-started
      fi ;;
  esac
}

# The PR's own line; prints `<state> <head> <mergeable> <branch> <createdAt> <merge sha>` on
# stdout for the caller, re-reading once while GitHub is still working out `mergeable`.
read_pr() {
  local n=$1 info fields='"\(.state)\t\(.headRefOid)\t\(.mergeable)\t\(.headRefName)\t\(.createdAt)\t\(.mergeCommit.oid // "-")"'
  # `|| return 1`: read_pr only ever runs inside $(…), where bash turns `set -e` off, so a failed read
  # has to be passed on by hand or the caller would go on with an empty line.
  info=$(gh_read gh pr view "$n" --json state,headRefOid,mergeable,headRefName,createdAt,mergeCommit --jq "$fields") || return 1
  case "$info" in
    OPEN"$tab"*"$tab"UNKNOWN"$tab"*)
      sleep 3
      info=$(gh_read gh pr view "$n" --json state,headRefOid,mergeable,headRefName,createdAt,mergeCommit --jq "$fields") || return 1 ;;
  esac
  printf '%s\n' "$info"
}

# One PR's activity read in a subshell of its own, so a failed read stops only that PR: it
# prints a `read-failed` line, and the other PRs are still read.
read_activity_or_report() {
  local rc
  set +e
  ( set -e; read_pr_activity "$@" ) 2>"$tmp/pr-err"
  rc=$?
  set -e
  [ "$rc" -eq 0 ] || out read-failed "$1" "$(tail -n 1 "$tmp/pr-err")"
}

if [ -n "$only_pr" ]; then
  info=$(read_pr "$only_pr") || exit 1
  IFS="$tab" read -r state head mergeable branch created _ <<EOF
$info
EOF
  out pr - "$only_pr" "$state" "$head" "$mergeable" "$branch" "$created"
  read_pr_activity "$only_pr" "$head" "$created"
  exit 0
fi

# ---------------------------------------------------------------------------------------------
# bd: the sub-epic, its beads and their comments. bd prints JSON only, so python3 reads it.
# ---------------------------------------------------------------------------------------------
command -v bd >/dev/null 2>&1 || die "bd isn't installed"
# -X utf8 below: bd writes UTF-8, and without it Python reads and prints in the platform's default
# encoding (cp1252 on Windows), where the "—" in a plan's Step and Group lines never matches.
# -I ignores PYTHONUTF8, so the flag is the only way to set it.
command -v python3 >/dev/null 2>&1 ||
  die "python3 isn't installed, and reading bd's JSON needs it; --pr <PR> still reads a PR without it"
bd show "$sub" --json >"$tmp/sub.json" 2>"$err" || die "bd show $sub failed: $(head -n 1 "$err")"
bd children "$sub" --json >"$tmp/children.json" 2>"$err" || die "bd children $sub failed: $(head -n 1 "$err")"
bd comments "$sub" --json >"$tmp/sub-comments.json" 2>"$err" || die "bd comments $sub failed: $(head -n 1 "$err")"

ids=$(python3 -I -X utf8 - "$tmp" <<'PY'
import json, os, sys
tmp = sys.argv[1]
sub = json.load(open(os.path.join(tmp, "sub.json")))[0]
children = json.load(open(os.path.join(tmp, "children.json"))) or []
print(sub.get("parent") or "-")
for c in children:
    print(c["id"])
PY
) || die "couldn't read bd's JSON for $sub"
epic=$(printf '%s\n' "$ids" | head -n 1)
beads=$(printf '%s\n' "$ids" | sed '1d')
[ -n "$beads" ] || die "$sub has no child beads: give the sub-epic of a wave"
if [ "$epic" != - ]; then
  bd show "$epic" --json >"$tmp/epic.json" 2>"$err" || die "bd show $epic failed: $(head -n 1 "$err")"
fi
for b in $beads; do
  bd comments "$b" --json >"$tmp/c-$b.json" 2>"$err" || die "bd comments $b failed: $(head -n 1 "$err")"
done
: >"$tmp/others.txt"
if [ "$deferred_from_pr" = yes ] && [ "$epic" != - ]; then
  # The epic's other waves' beads, where a deferral straight from triage lands.
  bd children "$epic" --json >"$tmp/waves.json" 2>"$err" || die "bd children $epic failed: $(head -n 1 "$err")"
  waves=$(python3 -I -X utf8 -c 'import json, sys; [print(c["id"]) for c in (json.load(open(sys.argv[1])) or []) if c["id"] != sys.argv[2]]' \
    "$tmp/waves.json" "$sub") || die "couldn't read bd's JSON for $epic"
  for w in $waves; do
    bd children "$w" --json >"$tmp/wave-$w.json" 2>"$err" || die "bd children $w failed: $(head -n 1 "$err")"
    others=$(python3 -I -X utf8 -c 'import json, sys; [print(c["id"]) for c in (json.load(open(sys.argv[1])) or [])]' \
      "$tmp/wave-$w.json") || die "couldn't read bd's JSON for $w"
    for o in $others; do
      bd comments "$o" --json >"$tmp/o-$o.json" 2>"$err" || die "bd comments $o failed: $(head -n 1 "$err")"
      printf '%s\n' "$o" >>"$tmp/others.txt"
    done
  done
fi

# Prints the bd lines to bd.out, and writes for the git and GitHub reads below:
#   beads.tsv   id status ref-number merged-pr merged-sha own-files generated-files waits
#               (lists joined with |, - when empty)
#   refresh.tsv the latest Refresh PR number, and the sha of the latest Refresh merged or
#               Refresh not needed comment; then the latest Refresh merged PR number
python3 -I -X utf8 - "$tmp" "$sub" >"$tmp/bd.out" <<'PY' || die "couldn't read bd's JSON for $sub"
import json, os, re, sys

tmp, sub_id = sys.argv[1], sys.argv[2]


def load(name, default=None):
    path = os.path.join(tmp, name)
    if not os.path.exists(path):
        return default
    with open(path) as f:
        data = json.load(f)
    return data if data is not None else default


def ordered(comments):
    # Later means added later; bd lists them oldest first, and a stable sort keeps that
    # order for comments added in the same second.
    return sorted(comments or [], key=lambda c: c.get("created_at") or "")


def first_line(text):
    for line in (text or "").splitlines():
        if line.strip():
            return line.strip().replace("\t", " ")
    return ""


def out(*fields):
    print("\t".join(str(f) for f in fields))


STEP = r"\d+(?:\.\d+)?"
KINDS = ("code-change", "review-only", "research", "docs", "test-only")
# The prefixes of the comments state-formats.md defines on a bead; a blocked note has none.
PREFIXES = ("Files:", "Needs outside this bead", "Finding [", "Resolved ", "Deferred ",
            "Declined ", "Cause for ", "Waits for ", "Merged in PR ", "Review retried ")
sub = load("sub.json")[0]
epic = (load("epic.json") or [{}])[0]
children = sorted(load("children.json", []),
                  key=lambda c: [int(p) if p.isdigit() else -1 for p in c["id"].split(".")[1:]])
child_ids = {c["id"] for c in children}
sub_comments = ordered(load("sub-comments.json", []))

out("sub-epic", sub["id"], sub.get("status", "-"), sub.get("title", ""))
if epic:
    out("epic", epic.get("id", "-"), epic.get("title", ""))
out("ship-sessions", sum(1 for c in sub_comments if c["text"].startswith("Ship session ")))

# The latest manual test plan, and each step's current result.
plans = [c for c in sub_comments if c["text"].startswith("Manual test plan")]
plan = plans[-1] if plans else None
steps = {}  # step -> (group, beads, mark, finding id)
step_lines = []  # (step, beads, the line a Finding's Re-test: takes)
groups = []  # (g, title)
if plan:
    group = None
    for line in plan["text"].splitlines():
        m = re.match(r"^Group (\d+) of \d+ — (.*)$", line.strip())
        if m:
            group = m.group(1)
            groups.append((group, m.group(2)))
            continue
        m = re.match(r"^Step (" + STEP + r") — (.*?) \[([^\]]*)\]: (.*) — "
                     r"(pass(?: \(re-tested [^)]*\))?|fail \(finding ([0-9a-f-]+)\)|blocked|not run)\s*$",
                     line.strip())
        if m:
            step = m.group(1)
            g = step.split(".")[0] if "." in step else group
            beads = [b.strip() for b in m.group(3).split(",") if b.strip()]
            mark = m.group(5)
            kind = "pass" if mark.startswith("pass") else "fail" if mark.startswith("fail") else \
                "blocked" if mark == "blocked" else "not-run"
            steps[step] = (g, beads, kind, (m.group(6) or "")[:8])
            step_lines.append((step, ", ".join(beads), "Step %s — %s: %s" % (step, m.group(2), m.group(4))))
    out("test-plan", plan["created_at"], plan["id"][:8], len(groups) or 1)
    for step, beads, text in step_lines:
        out("step", step, beads, text.replace("\t", " "))
else:
    out("test-plan", "none")

bead_comments = {}
for child in children:
    bead_comments[child["id"]] = ordered(load("c-%s.json" % child["id"], []))


def current_result(step):
    """state-formats.md's `A step's current result`: the newest of the plan's mark, a later
    Re-tested naming the step, and a later manual-test Finding on one of the step's beads."""
    g, beads, kind, fid = steps.get(step, (None, [], "not-run", ""))
    result = kind if kind != "fail" else "fail:" + fid
    when = plan["created_at"] if plan else ""
    for c in sub_comments:
        m = re.match(r"^Re-tested \S+: steps (.*) pass\s*$", first_line(c["text"]))
        if m and step in re.findall(STEP, m.group(1)) and c["created_at"] >= when:
            result, when = "pass", c["created_at"]
    for b in beads:
        for c in bead_comments.get(b, []):
            m = re.match(r"^Finding \[manual test, step (" + STEP + r")(?: of \d+)?\]:", c["text"])
            if m and m.group(1) == step and c["created_at"] >= when:
                result, when = "fail:" + c["id"][:8], c["created_at"]
    return result


if plan:
    for g, title in groups:
        members = [s for s, v in steps.items() if v[0] == g]
        if members and all(current_result(s) == "not-run" for s in members):
            out("group-left", g, title)

# The re-test list: steps a Re-test needed names, and steps the plan marks blocked or not run,
# less any a later Re-tested names.
needed = {}  # step -> (why, when)
if plan:
    for s, v in steps.items():
        if v[2] in ("blocked", "not-run"):
            needed[s] = (v[2], plan["created_at"])
for c in sub_comments:
    m = re.match(r"^Re-test needed after (\S+): steps (.*)$", first_line(c["text"]))
    if m:
        for s in re.findall(STEP, m.group(2)):
            if s not in needed or c["created_at"] >= needed[s][1]:
                needed[s] = ("needed-after:" + m.group(1), c["created_at"])
for s in sorted(needed, key=lambda x: [int(p) for p in x.split(".")]):
    why, when = needed[s]
    covered = False
    for c in sub_comments:
        m = re.match(r"^Re-tested \S+: steps (.*) pass\s*$", first_line(c["text"]))
        if m and s in re.findall(STEP, m.group(1)) and c["created_at"] > when:
            covered = True
    if not covered:
        out("retest", s, why, current_result(s) if plan else "not-run")

# The beads.
rows = []
files_of = {}
merged_of = {}
for child in children:
    bid = child["id"]
    comments = bead_comments[bid]
    labels = child.get("labels") or []
    kind = next((l for l in labels if l in KINDS), "-")
    ref = child.get("external_ref") or ""
    m = re.match(r"^gh-(\d+)$", ref)
    ref_n = m.group(1) if m else "-"
    out("bead", bid, child.get("status", "-"), kind, ref or "-", child.get("title", ""))

    own, generated = [], []
    for c in comments:
        if c["text"].startswith("Files:"):
            for item in c["text"][len("Files:"):].replace("\n", " ").split(","):
                item = item.strip()
                if not item:
                    continue
                if item.endswith(" (generated)"):
                    path, how = item[:-len(" (generated)")].strip(), "generated"
                elif item.endswith(" (deleted)"):
                    path, how = item[:-len(" (deleted)")].strip(), "deleted"
                else:
                    path, how = item, "own"
                target = generated if how == "generated" else own
                if path not in target:
                    target.append(path)
                    out("file", bid, path, how)
    files_of[bid] = own

    closed = {}
    for c in comments:
        m = re.match(r"^(Resolved|Deferred|Declined) ([0-9a-f][0-9a-f-]{7,})", c["text"])
        if m:
            closed.setdefault(m.group(2)[:8], []).append(c)
    causes = set()
    for c in comments:
        m = re.match(r"^Cause for ([0-9a-f][0-9a-f-]{7,}):", c["text"])
        if m:
            causes.add(m.group(1)[:8])
    for c in comments:
        if not c["text"].startswith("Finding ["):
            continue
        fid = c["id"][:8]
        if any(o["created_at"] >= c["created_at"] for o in closed.get(fid, [])):
            continue
        head = first_line(c["text"])
        m = re.match(r"^Finding \[(.*?)\]: (.*)$", head)
        source, summary = (m.group(1), m.group(2)) if m else ("-", head)
        out("finding", bid, fid, "cause" if fid in causes else "-", source, summary)
    for c in comments:
        m = re.match(r"^Deferred ([0-9a-f][0-9a-f-]{7,}): to (\S+?),\s*(.*)$", first_line(c["text"]))
        if m:
            scope = "this-wave" if m.group(2) in child_ids else "later"
            out("deferred", bid, m.group(1)[:8], m.group(2), scope, m.group(3))

    merged_pr = merged_sha = "-"
    for c in comments:
        m = re.match(r"^Merged in PR #(\d+) as ([0-9a-f]{40})", c["text"])
        if m:
            merged_pr, merged_sha = m.group(1), m.group(2)
    if merged_sha != "-":
        out("merged", bid, merged_pr, merged_sha)
        merged_of[bid] = merged_sha

    waits = []
    for c in comments:
        m = re.match(r"^Waits for (\S+?):", c["text"])
        if m and m.group(1) not in waits:
            waits.append(m.group(1))
    for c in comments:
        m = re.match(r"^Review retried on PR #(\d+) at ([0-9a-f]{40})", c["text"])
        if m:
            out("retried", bid, m.group(1), m.group(2), c["created_at"])
    for c in comments:
        if c["text"].startswith("Needs outside this bead"):
            out("needs-outside", bid, first_line(c["text"]))
    if child.get("status") == "blocked":
        notes = [c for c in comments if not c["text"].startswith(PREFIXES)]
        if notes:
            out("blocked-note", bid, notes[-1]["id"][:8], first_line(notes[-1]["text"]))
        else:
            out("blocked-note", bid, "-", "-")
    rows.append([bid, child.get("status", "-"), ref_n, merged_pr, merged_sha,
                 "|".join(own) or "-", "|".join(generated) or "-", "|".join(waits) or "-"])

for r in rows:
    for other in r[7].split("|"):
        if other != "-":
            out("waits-for", r[0], other, ("merged:" + merged_of[other]) if other in merged_of else "unmerged")

# A non-generated file two beads list whose PRs haven't merged is split by hunk.
owners = {}
for bid, own in files_of.items():
    if bid in merged_of:
        continue
    for path in own:
        owners.setdefault(path, []).append(bid)
for path, who in sorted(owners.items()):
    if len(who) > 1:
        out("shared-file", path, *who)

# The sub-epic's own records: Review retried for the refresh PR, and the refresh comments.
refresh_pr = merged = not_needed = None
for c in sub_comments:
    text = c["text"]
    m = re.match(r"^Review retried on PR #(\d+) at ([0-9a-f]{40})", text)
    if m:
        out("retried", "sub-epic", m.group(1), m.group(2), c["created_at"])
    m = re.match(r"^Refresh PR #(\d+)\s*$", first_line(text))
    if m:
        refresh_pr = m.group(1)
    m = re.match(r"^Refresh merged in PR #(\d+) as ([0-9a-f]{40})", text)
    if m:
        merged = (m.group(1), m.group(2), c["created_at"])
    m = re.match(r"^Refresh not needed at ([0-9a-f]{7,40})", text)
    if m:
        not_needed = (m.group(1), c["created_at"])
# Triage items deferred straight from this wave's PRs to beads in other waves.
wave_prs = {r[2] for r in rows if r[2] != "-"} | ({refresh_pr} if refresh_pr else set())
with open(os.path.join(tmp, "others.txt")) as f:
    others = [line.strip() for line in f if line.strip()]
for other in others:
    for c in ordered(load("o-%s.json" % other, [])):
        m = re.match(r"^Deferred from PR #(\d+) review:", c["text"])
        if m and m.group(1) in wave_prs:
            out("deferred-from-pr", other, m.group(1), first_line(c["text"]))

if refresh_pr:
    out("refresh", "pr", refresh_pr)
if merged:
    out("refresh", "merged", merged[0], merged[1])
if not_needed:
    out("refresh", "not-needed", not_needed[0])
latest = sorted([x for x in (merged, not_needed) if x], key=lambda x: x[-1])

with open(os.path.join(tmp, "refresh.tsv"), "w") as f:
    f.write("%s\t%s\n" % (refresh_pr or "-", latest[-1][-2] if latest else "-"))
    f.write("%s\n" % (merged[0] if merged else "-"))
with open(os.path.join(tmp, "beads.tsv"), "w") as f:
    for r in rows:
        f.write("\t".join(r) + "\n")
PY
cat "$tmp/bd.out"
[ "$bd_only" = no ] || exit 0

# ---------------------------------------------------------------------------------------------
# git: this checkout, the wave branch, the wave's worktree and the branches still here.
# ---------------------------------------------------------------------------------------------
top=$(git rev-parse --show-toplevel 2>"$err") || die "not in a git checkout: $(head -n 1 "$err")"
current=$(git branch --show-current)
tracked=$(git status --porcelain --untracked-files=no | grep -c . || true)
untracked=$(git status --porcelain | grep -c '^??' || true)
out checkout "$top" "${current:-HEAD}" "$tracked" "$untracked"

wave=$(git branch --list "feature/$sub-*" --format='%(refname:short)' | head -n 1)
if [ -n "$wave" ]; then
  if git rev-parse --verify --quiet "origin/$base" >/dev/null; then
    out wave-branch "$wave" "$(git rev-list --count "origin/$base..$wave")"
  else
    out wave-branch "$wave" -
  fi
else
  out wave-branch none
fi
worktrees=$(git worktree list --porcelain)
wt=$(printf '%s\n' "$worktrees" | sed -n "s|^worktree \(.*/\.claude/worktrees/$sub-[^/]*\)\$|\1|p" | head -n 1)
out wave-worktree "${wt:-none}"

# The branches on GitHub, read live, so a branch GitHub deleted at its merge isn't listed from a
# stale remote-tracking ref.
remote_heads=$(git ls-remote --heads origin 2>"$err" | sed 's|^[0-9a-f]*[[:space:]]*refs/heads/||') ||
  die "git ls-remote --heads origin failed: $(head -n 1 "$err")"

remote_matching() { # the names on GitHub that match a glob
  local name
  while IFS= read -r name; do
    [ -n "$name" ] || continue
    # shellcheck disable=SC2254 # the pattern is a glob on purpose
    case "$name" in $1) printf '%s\n' "$name" ;; esac
  done <<EOF
$remote_heads
EOF
}

# Branches named after the wave, its beads or its refresh, here and on GitHub.
list_branch() {
  local who=$1 pattern=$2 local_b remote_b name
  local_b=$(git branch --list "$pattern" --format='%(refname:short)')
  remote_b=$(remote_matching "$pattern")
  for name in $(printf '%s\n%s\n' "$local_b" "$remote_b" | grep . | sort -u); do
    if grep -qxF "$name" <<<"$local_b" && grep -qxF "$name" <<<"$remote_b"; then
      out branch "$who" "$name" both
    elif grep -qxF "$name" <<<"$local_b"; then
      out branch "$who" "$name" local
    else
      out branch "$who" "$name" remote
    fi
  done
}
list_branch wave "feature/$sub-*"
while IFS="$tab" read -r bid _; do
  list_branch "$bid" "feature/$bid-*"
done <"$tmp/beads.tsv"
list_branch refresh "chore/$sub-refresh-generated-files"
# Worktrees checked out on the wave branch, a bead branch or the refresh branch.
printf '%s\n' "$worktrees" | awk -v sub_id="$sub" -v OFS="$tab" '
  /^worktree / { path = substr($0, 10) }
  /^branch refs\/heads\// {
    b = substr($0, 19)
    if (index(b, "feature/" sub_id "-") == 1 || index(b, "feature/" sub_id ".") == 1 ||
        b == "chore/" sub_id "-refresh-generated-files") print "worktree", path, b
  }'

# ---------------------------------------------------------------------------------------------
# GitHub: each bead's PR, then the refresh PR.
# ---------------------------------------------------------------------------------------------
contains() { git merge-base --is-ancestor "$1" "$2" 2>/dev/null; }
has_ref() { git rev-parse --verify --quiet "$1" >/dev/null; }
changed_in() { # did merge commit $1 change path $2? It needs the commit, so fetch first.
  has_ref "$1^{commit}" || die "git doesn't have $1: run git fetch origin first"
  ! git diff --quiet "$1^" "$1" -- "$2"
}

# Every generated file any bead lists, and every file shipped once per wave: the files whose
# merges can leave another PR's copy stale.
generated_all=$(cut -f7 "$tmp/beads.tsv" | tr '|' '\n' | grep -v '^-$' || true)
rest=$once
while [ -n "$rest" ]; do generated_all="$generated_all
${rest%%"$tab"*}"; rest=${rest#*"$tab"}; done
generated_all=$(printf '%s\n' "$generated_all" | grep . | sort -u || true)

# Each bead's merge as GitHub has it, for beads whose Merged in PR comment is missing.
: >"$tmp/github-merges.tsv"
merged_shas=$(cut -f1,5 "$tmp/beads.tsv")

while IFS="$tab" read -r bid _ ref_n _ merged_sha own generated waits <&3; do
  n=$ref_n
  if [ "$n" = - ]; then
    # No PR ref: look for a PR on the bead's branch, here or on GitHub.
    names=$( { git branch --list "feature/$bid-*" --format='%(refname:short)'
               remote_matching "feature/$bid-*"; } | sort -u)
    for name in $names; do
      found=$(gh_read gh pr list --head "$name" --state all --json number,state \
        --jq '.[] | "\(.number)\t\(.state)"' | head -n 1)
      if [ -n "$found" ]; then
        out pr-unrecorded "$bid" "${found%%"$tab"*}" "${found#*"$tab"}" "$name"
        n=${found%%"$tab"*}
        break
      fi
    done
  fi
  if [ "$n" = - ]; then
    [ "$own$generated" = "--" ] || out no-pr "$bid"
    continue
  fi

  if ! info=$(read_pr "$n" 2>"$tmp/pr-err"); then
    out read-failed "$n" "$(tail -n 1 "$tmp/pr-err")"
    continue
  fi
  IFS="$tab" read -r state head mergeable branch created merge_sha <<EOF
$info
EOF
  out pr "$bid" "$n" "$state" "$head" "$mergeable" "$branch" "$created"
  case "$state" in
    MERGED)
      if [ "$merged_sha" = - ]; then
        out merged-unrecorded "$bid" "$n" "$merge_sha"
        printf '%s\t%s\t%s\n' "$bid" "$n" "$merge_sha" >>"$tmp/github-merges.tsv"
      fi
      continue ;;
    CLOSED)
      out closed-unmerged "$bid" "$n"
      continue ;;
  esac

  if has_ref "origin/$branch"; then
    # Does the bead branch have every change the wave branch has to the bead's own files?
    if [ -n "$wave" ] && [ "$own" != - ]; then
      rest="$own|"
      while [ -n "$rest" ]; do
        path=${rest%%|*}
        rest=${rest#*|}
        if grep -qF "shared-file$tab$path$tab" "$tmp/bd.out"; then
          out hunk-check "$bid" "$n" "$path"
        elif ! git diff --quiet "origin/$branch" "$wave" -- "$path" 2>/dev/null; then
          out missing-change "$bid" "$n" "$path"
        fi
      done
    fi
    # A generated file this PR carries (its branch changes it since it left the base branch),
    # when another bead's merge changed it too and this branch doesn't have that merge.
    if [ -n "$generated_all" ] && has_ref "origin/$base"; then
      fork=$(git merge-base "origin/$base" "origin/$branch")
      while IFS= read -r path; do
        [ -n "$path" ] || continue
        git diff --quiet "$fork" "origin/$branch" -- "$path" && continue
        while IFS="$tab" read -r other _ _ _ other_sha _; do
          [ "$other" != "$bid" ] && [ "$other_sha" != - ] || continue
          contains "$other_sha" "origin/$branch" && continue
          if changed_in "$other_sha" "$path"; then out stale-generated "$bid" "$n" "$path" "$other"; fi
        done <"$tmp/beads.tsv"
      done <<EOF
$generated_all
EOF
    fi
  fi
  # A Waits for whose named bead has merged, when this branch lacks that merge.
  if [ "$waits" != - ]; then
    rest="$waits|"
    while [ -n "$rest" ]; do
      other=${rest%%|*}
      rest=${rest#*|}
      other_sha=$(awk -F "$tab" -v id="$other" '$1 == id { print $2 }' <<<"$merged_shas")
      if [ -n "$other_sha" ] && [ "$other_sha" != - ] &&
         ! { has_ref "origin/$branch" && contains "$other_sha" "origin/$branch"; }; then
        out waits-unsynced "$bid" "$n" "$other"
      fi
    done
  fi
  read_activity_or_report "$n" "$head" "$created"
done 3<"$tmp/beads.tsv"

{ IFS="$tab" read -r refresh_pr refresh_sha; read -r refresh_merged_pr; } <"$tmp/refresh.tsv"
refresh_record_missing=no
if [ "$refresh_pr" != - ]; then
  if ! info=$(read_pr "$refresh_pr" 2>"$tmp/pr-err"); then
    out read-failed "$refresh_pr" "$(tail -n 1 "$tmp/pr-err")"
    state=unread
  else
    IFS="$tab" read -r state head mergeable branch created merge_sha <<EOF
$info
EOF
    out pr refresh "$refresh_pr" "$state" "$head" "$mergeable" "$branch" "$created"
  fi
  case "$state" in
    MERGED)
      if [ "$refresh_merged_pr" != "$refresh_pr" ]; then
        out merged-unrecorded refresh "$refresh_pr" "$merge_sha"
        refresh_sha=$merge_sha
        refresh_record_missing=yes
      fi ;;
    CLOSED) out closed-unmerged refresh "$refresh_pr" ;;
    OPEN)
      # The refresh branch has to contain every bead's merge, a later one such as a repair
      # bead's included.
      if has_ref "origin/$branch"; then
        while IFS="$tab" read -r bid _ _ _ bead_sha own generated _; do
          [ "$own$generated" != "--" ] || continue
          sha=$bead_sha
          if [ "$sha" = - ]; then
            sha=$(awk -F "$tab" -v id="$bid" '$1 == id { print $3 }' "$tmp/github-merges.tsv")
          fi
          [ -n "$sha" ] && [ "$sha" != - ] || continue
          contains "$sha" "origin/$branch" || out refresh-unsynced "$refresh_pr" "$bid"
        done <"$tmp/beads.tsv"
      fi
      read_activity_or_report "$refresh_pr" "$head" "$created" ;;
  esac
fi

# ---------------------------------------------------------------------------------------------
# The files the config ships once per wave: is the wave's refresh done?
# ---------------------------------------------------------------------------------------------
[ -n "$once" ] || exit 0
files=()
rest=$once
while [ -n "$rest" ]; do files+=("${rest%%"$tab"*}"); rest=${rest#*"$tab"}; done

# Each bead's merge: its Merged in PR comment, or, where that's missing, GitHub's.
merge_of() {
  local sha
  sha=$(awk -F "$tab" -v id="$1" '$1 == id { print $5 }' "$tmp/beads.tsv")
  if [ "$sha" = - ]; then
    sha=$(awk -F "$tab" -v id="$1" '$1 == id { print $3 }' "$tmp/github-merges.tsv")
  fi
  printf '%s\n' "${sha:--}"
}

with_files=$(awk -F "$tab" '$6 != "-" || $7 != "-"' "$tmp/beads.tsv" | wc -l | tr -d ' ')
if [ "$with_files" = 1 ]; then
  out one-bead-wave yes
  # A one-bead wave whose bead PR merged and changed those files, with no record of it yet.
  IFS="$tab" read -r only_bead _ only_ref merged_pr _ _ <<EOF
$(awk -F "$tab" '$6 != "-" || $7 != "-"' "$tmp/beads.tsv")
EOF
  only_sha=$(merge_of "$only_bead")
  if [ "$merged_pr" = - ]; then
    merged_pr=$(awk -F "$tab" -v id="$only_bead" '$1 == id { print $2 }' "$tmp/github-merges.tsv")
    [ -n "$merged_pr" ] || merged_pr=$only_ref
  fi
  if [ "$only_sha" != - ] && [ "$refresh_merged_pr" != "$merged_pr" ]; then
    has_ref "$only_sha^{commit}" || die "git doesn't have $only_sha: run git fetch origin first"
    if ! git diff --quiet "$only_sha^" "$only_sha" -- "${files[@]}"; then
      out refresh-unrecorded "$merged_pr" "$only_sha"
      refresh_sha=$only_sha
      refresh_record_missing=yes
    fi
  fi
else
  out one-bead-wave no
fi

# Done once the latest Refresh merged or Refresh not needed commit contains every bead's merge.
done_refresh=no
if [ "$refresh_sha" != - ]; then
  has_ref "$refresh_sha^{commit}" || die "git doesn't have $refresh_sha: run git fetch origin first"
  done_refresh=yes
  while IFS="$tab" read -r bid _ _ _ bead_sha own generated _; do
    [ "$own$generated" != "--" ] || continue
    sha=$(merge_of "$bid")
    if [ "$sha" = - ] || ! contains "$sha" "$refresh_sha"; then done_refresh=no; fi
    [ "$bead_sha" != - ] || [ "$sha" = - ] || refresh_record_missing=yes
  done <"$tmp/beads.tsv"
fi
if [ "$done_refresh" = yes ] && [ "$refresh_record_missing" = yes ]; then done_refresh=after-record; fi
out refresh-done "$done_refresh"
