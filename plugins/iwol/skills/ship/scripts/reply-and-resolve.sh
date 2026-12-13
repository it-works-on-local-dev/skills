#!/usr/bin/env bash
# reply-and-resolve.sh: post the outcome reply in one review thread, then resolve the thread
# with the reason that matches the reply.
#
# Usage:
#   bash reply-and-resolve.sh [--dry-run] --reason <reason> --body-file <file> <PR> <comment id>
#
#   <comment id>       the finding's comment id (a `finding` line from review-status.sh, or any
#                      comment's databaseId in the thread)
#   --reason <reason>  ADDRESSED for a `Fixed in` reply; WONT_FIX for a `Deferred to` reply, or a
#                      `Not changing this` reply to a valid point; INVALID ("Not an Issue") for a
#                      `Not changing this` reply to a point that doesn't apply or is already handled
#   --body-file <file> the reply, written to a file outside the working tree (mktemp prints one).
#                      It must start `Fixed in`, `Deferred to` or `Not changing this`; the footer
#                      `_🤖 Addressed by [Claude Code](https://claude.com/claude-code)_` is added on
#                      a line of its own when the file doesn't end with it.
#   --dry-run          do the reads and checks, print what would be posted and run, change nothing
#
# It finds the thread that holds the comment, replies through
# `repos/{owner}/{repo}/pulls/<PR>/comments/<comment id>/replies` with the body read from a file
# (so newlines, backticks and code fences survive), resolves the thread, and reads it back.
# A thread whose last comment is already a footer-signed reply isn't replied to again. A thread
# that's already resolved (by hand, or before it was re-decided) still gets its reply, but keeps
# its resolution as it is: the script never unresolves a thread. With the stub's approve: true,
# a review that runs while a thread the bot started is unresolved gives no approval, and GitHub
# reports no resolution reason to compare anyway. Exit status: 0 once the thread has its reply
# and is resolved (or, with --dry-run, once the checks pass); non-zero, with a one-line reason,
# otherwise.
set -euo pipefail

FOOTER='_🤖 Addressed by [Claude Code](https://claude.com/claude-code)_'

die() {
  printf 'reply-and-resolve.sh: %s\n' "$*" >&2
  exit 1
}

usage() {
  sed -n '2,/^set -euo pipefail$/p' "$0" | sed '$d' | sed 's/^# \{0,1\}//'
}

is_number() {
  case "$1" in ''|*[!0-9]*) return 1 ;; esac
}

dry_run=no
reason=""
body_file=""
pr=""
comment=""
while [ $# -gt 0 ]; do
  case "$1" in
    --dry-run) dry_run=yes; shift ;;
    --reason) [ $# -ge 2 ] || die "--reason needs a value"; reason=$2; shift 2 ;;
    --body-file) [ $# -ge 2 ] || die "--body-file needs a value"; body_file=$2; shift 2 ;;
    -h|--help) usage; exit 0 ;;
    -*) die "unknown option $1 (see --help)" ;;
    *)
      if [ -z "$pr" ]; then pr=$1
      elif [ -z "$comment" ]; then comment=$1
      else die "too many arguments: $1"
      fi
      shift ;;
  esac
done

is_number "$pr" || die "the PR number is required: the replies route needs it (see --help)"
is_number "$comment" || die "give the finding's numeric comment id after the PR number"
case "$reason" in
  ADDRESSED|WONT_FIX|INVALID) ;;
  *) die "--reason is ADDRESSED, WONT_FIX or INVALID" ;;
esac
[ -n "$body_file" ] || die "--body-file is required: a body passed inline breaks on newlines, backticks and code fences"
[ -s "$body_file" ] || die "the body file $body_file is missing or empty"

# A file left in the working tree shows up as a change, and stops a worktree from being removed.
if top=$(git rev-parse --show-toplevel 2>/dev/null); then
  top=$(cd "$top" && pwd -P)
  dir=$(cd "$(dirname "$body_file")" && pwd -P)
  case "$dir/" in
    "$top"/*) die "the body file is inside the working tree ($top); write it with mktemp instead" ;;
  esac
fi

body=$(cat "$body_file")
first=$(printf '%s\n' "$body" | awk 'NF { print; exit }')
case "$first" in
  "Fixed in "*)
    [ "$reason" = ADDRESSED ] || die "a 'Fixed in' reply is resolved ADDRESSED" ;;
  "Deferred to "*)
    [ "$reason" = WONT_FIX ] || die "a 'Deferred to' reply is resolved WONT_FIX" ;;
  "Not changing this"*)
    [ "$reason" != ADDRESSED ] || die "never resolve ADDRESSED when nothing changed: use WONT_FIX or INVALID" ;;
  *)
    die "the reply has to start 'Fixed in', 'Deferred to' or 'Not changing this', not: $first" ;;
esac
last=$(printf '%s\n' "$body" | awk 'NF { line = $0 } END { print line }')
if [ "$last" != "$FOOTER" ]; then
  body="$body

$FOOTER"
fi

tmpdir=${TMPDIR:-/tmp}
tmpdir=${tmpdir%/}
errfile=$(mktemp "$tmpdir/reply-and-resolve.XXXXXX")
post_file=$(mktemp "$tmpdir/reply-body.XXXXXX")
trap 'rm -f "$errfile" "$post_file"' EXIT
printf '%s\n' "$body" >"$post_file"

# The thread that holds the comment, read page by page, with its last comment and the reason
# GitHub reports it resolved with (often none, even when one was given).
# shellcheck disable=SC2016 # $owner, $repo, $number and $endCursor are GraphQL variables
query='query($owner: String!, $repo: String!, $number: Int!, $endCursor: String) {
  repository(owner: $owner, name: $repo) {
    pullRequest(number: $number) {
      reviewThreads(first: 100, after: $endCursor) {
        pageInfo { hasNextPage endCursor }
        nodes {
          id isResolved resolutionReason
          comments(first: 100) { nodes { databaseId } }
          lastComment: comments(last: 1) { nodes { body } }
        }
      }
    }
  }
}'
thread_jq='.data.repository.pullRequest.reviewThreads.nodes[]
| select(any(.comments.nodes[]; .databaseId == '"$comment"'))
| "\(.id)\t\(.isResolved)\t\(.resolutionReason // "-")\t\(if (.lastComment.nodes[0].body // "") | contains("Addressed by [Claude Code](https://claude.com/claude-code)") then "yes" else "no" end)"'
if ! thread=$(gh api graphql --paginate -F owner='{owner}' -F repo='{repo}' -F number="$pr" \
    -f query="$query" --jq "$thread_jq" 2>"$errfile"); then
  die "couldn't read PR #$pr's review threads: $(head -n 1 "$errfile")"
fi
[ -n "$thread" ] || die "no review thread on PR #$pr holds comment $comment"
tab=$(printf '\t')
IFS="$tab" read -r thread_id resolved current_reason replied <<EOF
$thread
EOF

# Post the reply unless the thread's last comment is already a footer-signed reply. Then resolve
# an unresolved thread with the reason that matches the reply. A resolved thread keeps its
# resolution as it is, whatever its reason: unresolving it, even for a moment, could cost an
# approval from a review running meanwhile.
post=yes
[ "$replied" = no ] || post=no
action=none
[ "$resolved" = true ] || action=resolve

if [ "$dry_run" = yes ]; then
  printf 'thread %s, resolved: %s, reason GitHub reports: %s, last comment is a footer-signed reply: %s\n' \
    "$thread_id" "$resolved" "$current_reason" "$replied"
  if [ "$post" = no ]; then
    echo "would post no reply: the thread's last comment is already a footer-signed reply"
  else
    printf 'would run: gh api -X POST repos/{owner}/{repo}/pulls/%s/comments/%s/replies -F body=@<file>\n' "$pr" "$comment"
    echo "with this body:"
    printf '%s\n' "$body" | sed 's/^/  | /'
  fi
  case "$action" in
    resolve) printf 'would run: gh api graphql resolveReviewThread threadId=%s reason=%s\n' "$thread_id" "$reason" ;;
    none) echo "would leave the thread resolved as it is: it was already resolved, and its reason stays as set (GitHub reports: $current_reason)" ;;
  esac
  exit 0
fi

if [ "$post" = no ]; then
  echo "the thread's last comment is already a footer-signed reply; posting none"
else
  if ! url=$(gh api -X POST "repos/{owner}/{repo}/pulls/$pr/comments/$comment/replies" \
      -F body=@"$post_file" --jq .html_url 2>"$errfile"); then
    die "the reply failed: $(head -n 1 "$errfile")"
  fi
  printf 'replied: %s\n' "$url"
fi

if [ "$action" = none ]; then
  echo "the thread was already resolved, so its resolution was left as set (GitHub reports reason: $current_reason)"
  exit 0
fi
# shellcheck disable=SC2016 # $threadId and $reason are GraphQL variables
mutation='mutation($threadId: ID!, $reason: PullRequestReviewThreadResolutionReason!) {
  resolveReviewThread(input: {threadId: $threadId, resolutionReason: $reason}) {
    thread { id isResolved }
  }
}'
if ! now=$(gh api graphql -f query="$mutation" -f threadId="$thread_id" -f reason="$reason" \
    --jq .data.resolveReviewThread.thread.isResolved 2>"$errfile"); then
  die "resolving thread $thread_id as $reason failed: $(head -n 1 "$errfile")"
fi
[ "$now" = true ] || die "thread $thread_id still reads as unresolved"
printf 'resolved %s as %s\n' "$thread_id" "$reason"
