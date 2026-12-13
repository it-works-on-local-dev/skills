#!/usr/bin/env bash
# changes-since-plan.sh: what has changed in this checkout since a saved manual test plan was made, and
# which of it the plan already covers. /iwol:summarize-and-test runs it when it carries on a split test.
# Read-only: it changes no file, no git state and nothing on GitHub.
#
# Usage:
#   bash changes-since-plan.sh [--leave-alone <path>]... <PR>
#   bash changes-since-plan.sh [--leave-alone <path>]... --plan <file>
#
#   <PR>                  the PR, number or URL, whose latest comment starting "Manual test plan" is the plan
#   --plan <file>         read the plan from a file instead
#   --leave-alone <path>  a path from the config's Files to leave alone section: untracked files at or under
#                         it are skipped. Give it once per path.
#
# It reads the plan's Head: and Covers uncommitted: lines and the files its "fixed in" and "fix tried in"
# results name. Then it looks at every file that differs from Head: (committed since or not), every untracked
# file, and every file Covers uncommitted: lists. It prints "head <the plan's Head:> now <HEAD>", one line per
# file, and "nothing new" when every file is covered:
#   covered <path>          unchanged since the plan covered it: nothing new
#   new <path> (<why>)      the plan doesn't cover it: its whole change is new
#   changed <path> <blob>   the plan covered it at <blob>: only the change since then is new
#   check <path> (<why>)    no blob to compare with: compare its diff from Head: with the plan's steps, and
#                           treat what no step covers as new
# Then, under a "=== <line>" header, each file that isn't covered gets its change: from its blob for changed,
# from Head: for the others (the whole file for an untracked one).
#
# Exit status: 0 when the check ran, whatever it found; 1 when it couldn't; 2 for a usage error. On any
# non-zero exit, the last line it prints, on stderr, is the reason.
#
# Needs only git, gh (its built-in --jq, no jq binary) and POSIX tools; runs on bash 3.2.

set -Eeuo pipefail

me=changes-since-plan.sh
tmp=""
reported=""
failed_line=""
failed_command=""
usage() { sed -n '2,30p' "$0" | sed 's/^# \{0,1\}//'; }
# Each way out with a non-zero status ends on a one-line reason.
usage_error() { usage >&2; echo "$me: $*" >&2; reported=1; exit 2; }
stop() { echo "$me: $*" >&2; reported=1; exit 1; }
finish() {
  local rc=$?
  if [ -n "$tmp" ]; then rm -rf "$tmp"; fi
  if [ "$rc" -ne 0 ] && [ -z "$reported" ]; then
    echo "$me: stopped at line ${failed_line:-?}, where this failed: ${failed_command:-unknown} (exit $rc)" >&2
  fi
}
trap 'failed_line=$LINENO; failed_command=$BASH_COMMAND' ERR
trap finish EXIT

leave_alone=()
pr=""
plan_file=""
while [ $# -gt 0 ]; do
  case "$1" in
    -h|--help) usage; exit 0 ;;
    --leave-alone)
      if [ $# -lt 2 ] || [ -z "$2" ]; then usage_error "--leave-alone needs a path"; fi
      leave_alone+=("${2%/}"); shift ;;
    --plan)
      if [ $# -lt 2 ] || [ -z "$2" ]; then usage_error "--plan needs a file"; fi
      plan_file=$2; shift ;;
    -*) usage_error "unknown option $1" ;;
    *)
      if [ -n "$pr" ]; then usage_error "give one PR"; fi
      pr=$1 ;;
  esac
  shift
done
if [ -n "$pr" ] && [ -n "$plan_file" ]; then usage_error "give a PR or --plan, not both"; fi
if [ -z "$pr" ] && [ -z "$plan_file" ]; then usage_error "give a PR or --plan <file>"; fi

git rev-parse --is-inside-work-tree >/dev/null 2>&1 || stop "not inside a git work tree"

tmp=$(mktemp -d "${TMPDIR:-/tmp}/changes-since-plan.XXXXXX")

# The plan, with any carriage returns a GitHub comment body carries taken out, and each line's leading spaces
# and list marker, so "- Head: …" reads as "Head: …".
if [ -n "$pr" ]; then
  case "$pr" in
    */pull/*) num=${pr##*/pull/}; num=${num%%[!0-9]*} ;;
    *) num=${pr#\#} ;;
  esac
  case "$num" in "" | *[!0-9]*) usage_error "not a PR number or URL: $pr" ;; esac
  command -v gh >/dev/null 2>&1 || stop "gh isn't installed, so the PR's plan can't be read"
  # Comments come oldest first, so the last match is the latest plan.
  ids=$(gh api --paginate "repos/{owner}/{repo}/issues/$num/comments" \
    --jq '.[] | select(.body | startswith("Manual test plan")) | .id' 2>"$tmp/err") \
    || stop "couldn't read PR #$num's comments: $(head -n 1 "$tmp/err")"
  id=$(printf '%s\n' "$ids" | sed '/^$/d' | tail -n 1)
  [ -n "$id" ] || stop "PR #$num has no comment starting \"Manual test plan\""
  gh api "repos/{owner}/{repo}/issues/comments/$id" --jq .body >"$tmp/raw" 2>"$tmp/err" \
    || stop "couldn't read comment $id: $(head -n 1 "$tmp/err")"
else
  { [ -f "$plan_file" ] && [ -r "$plan_file" ]; } || stop "can't read the plan file $plan_file"
  cp "$plan_file" "$tmp/raw"
fi
tr -d '\r' <"$tmp/raw" | sed -e 's/^[[:space:]]*//' -e 's/^[-*][[:space:]][[:space:]]*//' >"$tmp/plan"

# Paths from git are from the repository's root, and the plan's are compared from there too.
top=$(git rev-parse --show-toplevel)
cd "$top"
top_physical=$(pwd -P)

head_sha=$(sed -n 's/^Head:[[:space:]]*`\{0,1\}\([0-9a-fA-F]\{7,64\}\).*$/\1/p' "$tmp/plan" | tail -n 1 | tr 'A-F' 'a-f')
[ -n "$head_sha" ] || stop "the plan has no \"Head: <sha>\" line"
git cat-file -e "$head_sha^{commit}" 2>/dev/null || stop "the plan's Head: $head_sha isn't a commit this clone has"
now=$(git rev-parse HEAD)

hash_re='^[0-9a-fA-F]{7,64}$'
trim() { sed -e 's/^[[:space:]`]*//' -e 's/[[:space:]`.]*$//'; }
# A path from the plan, relative to the repository's root: without a leading "./" or the root's own path.
from_root() {
  local p=${1#./}
  case "$p" in
    "$top"/*) p=${p#"$top"/} ;;
    "$top_physical"/*) p=${p#"$top_physical"/} ;;
  esac
  printf '%s\n' "$p"
}

# Covers uncommitted: entries, one "<path><TAB><blob>" line each; <blob> is "deleted", a hash, or empty when
# the entry gives none.
covers_line=$({ grep '^Covers uncommitted:' "$tmp/plan" || true; } | tail -n 1)
printf '%s\n' "${covers_line#Covers uncommitted:}" | tr ',' '\n' | trim | while IFS= read -r entry; do
  case "$entry" in ""|none|"or none") continue ;; esac
  path=$entry
  blob=""
  case "$entry" in
    *@*)
      candidate=${entry##*@}
      case "$candidate" in
        deleted) path=${entry%@*}; blob=deleted ;;
        *)
          if [[ $candidate =~ $hash_re ]]; then
            path=${entry%@*}; blob=$(printf '%s\n' "$candidate" | tr 'A-F' 'a-f')
          fi ;;
      esac ;;
  esac
  path=$(printf '%s\n' "$path" | trim)
  printf '%s\t%s\n' "$(from_root "$path")" "$blob"
done >"$tmp/covers"

# Files a "fixed in <files>, re-test pass" or "fix tried in <files>" result names, each without backticks or a
# trailing ":<line>" or ":<line>:<column>".
{ grep '^Step ' "$tmp/plan" || true; } \
  | sed -n -e 's/.*fix tried in \(.*\)$/\1/p' -e 's/.*fixed in \(.*\), re-test pass.*$/\1/p' \
  | tr ',' '\n' | trim | sed -e 's/:[0-9][0-9]*\(:[0-9][0-9]*\)\{0,1\}$//' | trim \
  | while IFS= read -r p; do from_root "$p"; done | sed '/^$/d' | sort -u >"$tmp/fixed"

left_alone() {
  local l
  for l in ${leave_alone[@]+"${leave_alone[@]}"}; do
    case "$1" in "$l" | "$l"/*) return 0 ;; esac
  done
  return 1
}

git -c core.quotePath=false diff --name-only --no-renames "$head_sha" -- >"$tmp/tracked" \
  || stop "git diff from $head_sha failed"
git -c core.quotePath=false ls-files --others --exclude-standard >"$tmp/all-untracked" \
  || stop "git couldn't list the untracked files"
: >"$tmp/untracked"
while IFS= read -r f; do
  left_alone "$f" || printf '%s\n' "$f" >>"$tmp/untracked"
done <"$tmp/all-untracked"
{ cat "$tmp/tracked" "$tmp/untracked"; cut -f1 "$tmp/covers"; } | sed '/^$/d' | sort -u >"$tmp/files"

exists() { [ -e "$1" ] || [ -L "$1" ]; }
is_untracked() { grep -Fxq -- "$1" "$tmp/untracked"; }

# The change since <blob>, the whole file for "whole", or, with neither, the change since Head: (the whole file
# when it's untracked).
show_change() {
  local f=$1 blob=${2:-} rc=0
  if [ "$blob" = whole ]; then
    diff -u /dev/null "$f" || rc=$?
  elif [ -n "$blob" ]; then
    local target=$f
    exists "$f" || target=/dev/null
    git cat-file blob "$blob" | diff -u - "$target" || rc=$?
  elif is_untracked "$f"; then
    diff -u /dev/null "$f" || rc=$?
  else
    git diff --no-color --no-ext-diff "$head_sha" -- "$f" || rc=$?
  fi
  [ "$rc" -le 1 ] || stop "couldn't show the change to $f"
}

: >"$tmp/list"
: >"$tmp/changes"
report() {
  printf '%s\n' "$1" >>"$tmp/list"
  case "$1" in
    covered*) ;;
    *) { printf '=== %s\n' "$1"; show_change "$2" "${3:-}"; } >>"$tmp/changes" ;;
  esac
}

while IFS= read -r f; do
  if listed=$(awk -F '\t' -v p="$f" '$1 == p { b = $2; found = 1 } END { if (found) print b; exit !found }' "$tmp/covers"); then
    case "$listed" in
      "") report "check $f (Covers uncommitted: gives it no blob)" "$f" ;;
      deleted)
        if exists "$f"; then report "new $f (back since the plan covered it as deleted)" "$f" whole
        else report "covered $f"; fi ;;
      *)
        if ! exists "$f"; then
          if git cat-file -e "$listed" 2>/dev/null; then report "new $f (deleted since the plan covered it)" "$f" "$listed"
          else report "new $f (deleted since the plan covered it)" "$f"; fi
        elif ! current=$(git hash-object -- "$f" 2>/dev/null); then
          report "check $f (git can't hash it)" "$f"
        else
          case "$current" in
            "$listed"*) report "covered $f" ;;
            *)
              if git cat-file -e "$listed" 2>/dev/null; then report "changed $f $listed" "$f" "$listed"
              else report "check $f (its blob $listed is gone from git, which prunes unreferenced objects)" "$f"; fi ;;
          esac
        fi ;;
    esac
  elif grep -Fxq -- "$f" "$tmp/fixed"; then
    report "check $f (a fix result names it, but Covers uncommitted: doesn't list it)" "$f"
  elif is_untracked "$f"; then
    report "new $f (untracked, not in the plan)" "$f"
  else
    report "new $f (changed since Head:, not in the plan)" "$f"
  fi
done <"$tmp/files"

echo "head $head_sha now $now"
cat "$tmp/list"
if [ -s "$tmp/changes" ]; then
  cat "$tmp/changes"
else
  echo "nothing new"
fi
