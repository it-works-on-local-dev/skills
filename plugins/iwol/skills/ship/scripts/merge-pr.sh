#!/usr/bin/env bash
# merge-pr.sh: do every read and check a PR's merge needs, then print the merge command.
# It never merges: the session runs the printed command as a Bash call of its own, so the
# merge stays visible to the user's permission rules.
#
# Usage:
#   bash merge-pr.sh --method squash --head <sha> [--delete-branch] [--release-as <X.Y.Z>] <PR>
#   bash merge-pr.sh --method merge --head <sha> --subject-format-file <file> --body-format-file <file>
#                    [--release-as <X.Y.Z>] <PR>
#
#   --method squash|merge    the config's `Merge method:`
#   --head <sha>             the full head SHA whose CI (and review) you checked; the printed
#                            command pins the merge to it with --match-head-commit
#   --delete-branch          squash only, when the config says the skill passes it: first checks
#                            that the local branch, if it's here, has nothing beyond <sha>
#   --subject-format-file <file>, --body-format-file <file>
#                            merge only: files outside the working tree, each holding the config's
#                            subject or body format as one jq string over the PR's title, number
#                            and headRefName, such as "\(.title) (#\(.number))". In a file, an
#                            apostrophe is just '.
#   --subject-format <jq>, --body-format <jq>
#                            the same, given on the command line in single quotes, where an
#                            apostrophe can't appear: write it as \u0027 inside the jq string
#   --release-as <X.Y.Z>     only when the user asks for release-please's override: puts the footer
#                            `Release-As: X.Y.Z` in the commit that reaches the base branch
#
# Checks, in order: the PR is open, isn't a draft, its head is still <sha>, it doesn't conflict
# with its base, the reads printed a one-line subject (and, under merge, the body read worked),
# and, with --delete-branch, the local branch's unpushed-commit check ran clean. On success it
# prints exactly one line on stdout, the `gh pr merge …` command, with the subject single-quoted
# ('\'' for each apostrophe) so the shell expands nothing in it. Under merge, the body is in a
# file outside the working tree, named in --body-file. Notes go to stderr.
#
# Exit status: 0 with the command printed; non-zero with a one-line reason when a check fails.
# Read-only on GitHub. With --delete-branch it runs `git fetch origin pull/<PR>/head`.
set -euo pipefail

die() {
  printf 'merge-pr.sh: %s\n' "$*" >&2
  exit 1
}

note() {
  printf 'merge-pr.sh: %s\n' "$*" >&2
}

usage() {
  sed -n '2,/^set -euo pipefail$/p' "$0" | sed '$d' | sed 's/^# \{0,1\}//'
}

# Print $1 as one single-quoted shell word: every ' becomes '\'' and nothing else changes.
shell_quote() {
  local s=$1 q="'"
  printf "'%s'" "${s//$q/$q\\$q$q}"
}

is_sha() {
  case "$1" in *[!0-9a-f]*) return 1 ;; esac
  [ "${#1}" -eq 40 ]
}

is_version() {
  printf '%s\n' "$1" | grep -E '^[0-9]+\.[0-9]+\.[0-9]+([-+][0-9A-Za-z.-]+)?$' >/dev/null
}

# Fail when a path is inside this repository's working tree: a file left there shows up as a
# change, and stops a worktree from being removed.
outside_worktree() {
  local path=$1 top dir
  top=$(git rev-parse --show-toplevel 2>/dev/null) || return 0
  top=$(cd "$top" && pwd -P)
  dir=$(cd "$(dirname "$path")" && pwd -P)
  case "$dir/" in "$top"/*) return 1 ;; esac
  return 0
}

# Build the merge command from values already read and checked. Kept separate so a test can
# feed it any title.
build_command() {
  local pr=$1 method=$2 head=$3 subject=$4 body=$5 delete_branch=$6
  local cmd="gh pr merge $pr"
  if [ "$method" = squash ]; then
    cmd="$cmd --squash"
    [ "$delete_branch" = yes ] && cmd="$cmd --delete-branch"
    cmd="$cmd --match-head-commit $head --subject $(shell_quote "$subject") --body $(shell_quote "$body")"
  else
    # Under merge, $body is the path of the file that holds the body.
    cmd="$cmd --merge --match-head-commit $head --subject $(shell_quote "$subject") --body-file $(shell_quote "$body")"
  fi
  printf '%s\n' "$cmd"
}

main() {
  local method="" head="" pr="" delete_branch=no subject_format="" body_format="" release_as=""
  local subject_file="" body_file=""
  while [ $# -gt 0 ]; do
    case "$1" in
      --method) [ $# -ge 2 ] || die "--method needs a value"; method=$2; shift 2 ;;
      --head) [ $# -ge 2 ] || die "--head needs a value"; head=$2; shift 2 ;;
      --delete-branch) delete_branch=yes; shift ;;
      --subject-format) [ $# -ge 2 ] || die "--subject-format needs a value"; subject_format=$2; shift 2 ;;
      --body-format) [ $# -ge 2 ] || die "--body-format needs a value"; body_format=$2; shift 2 ;;
      --subject-format-file) [ $# -ge 2 ] || die "--subject-format-file needs a file"; subject_file=$2; shift 2 ;;
      --body-format-file) [ $# -ge 2 ] || die "--body-format-file needs a file"; body_file=$2; shift 2 ;;
      --release-as) [ $# -ge 2 ] || die "--release-as needs a value"; release_as=$2; shift 2 ;;
      -h|--help) usage; exit 0 ;;
      -*) die "unknown option $1 (see --help)" ;;
      *) [ -z "$pr" ] || die "one PR only (got $pr and $1)"; pr=$1; shift ;;
    esac
  done

  case "$pr" in ''|*[!0-9]*) die "name the PR by its number (see --help)" ;; esac
  # A format from a file needs no shell quoting, so an apostrophe in it is just '.
  local f
  for f in "$subject_file" "$body_file"; do
    [ -n "$f" ] || continue
    [ -s "$f" ] || die "the format file $f is missing or empty"
    outside_worktree "$f" || die "the format file $f is inside the working tree; write it where mktemp puts files"
  done
  if [ -n "$subject_file" ]; then
    [ -z "$subject_format" ] || die "give --subject-format or --subject-format-file, not both"
    subject_format=$(cat "$subject_file")
  fi
  if [ -n "$body_file" ]; then
    [ -z "$body_format" ] || die "give --body-format or --body-format-file, not both"
    body_format=$(cat "$body_file")
  fi
  case "$method" in
    squash)
      [ -z "$subject_format$body_format" ] || die "--subject-format and --body-format are for --method merge"
      ;;
    merge)
      [ -n "$subject_format" ] && [ -n "$body_format" ] ||
        die "--method merge needs the subject and body formats (--subject-format-file and --body-format-file), from the config's Merge method: line"
      [ "$delete_branch" = no ] || die "--delete-branch is for --method squash"
      ;;
    *) die "--method is squash or merge, as the config's Merge method: line says" ;;
  esac
  is_sha "$head" || die "--head needs the full 40-character head SHA you checked CI for, not '$head'"
  [ -z "$release_as" ] || is_version "$release_as" || die "--release-as takes a version such as 1.4.2, not '$release_as'"

  # 1. The PR's state, re-read while GitHub is still working out whether it conflicts.
  local info state draft current branch mergeable tries=0
  while :; do
    info=$(gh pr view "$pr" --json state,isDraft,headRefOid,headRefName,mergeable \
      --jq '"\(.state)\t\(.isDraft)\t\(.headRefOid)\t\(.headRefName)\t\(.mergeable)"') ||
      die "couldn't read PR #$pr"
    IFS=$'\t' read -r state draft current branch mergeable <<EOF
$info
EOF
    [ "$mergeable" = UNKNOWN ] && [ "$tries" -lt 3 ] || break
    tries=$((tries + 1))
    sleep 3
  done
  [ "$state" = OPEN ] || die "PR #$pr is $state, not open"
  [ "$draft" = false ] || die "PR #$pr is a draft: never merge a draft; ask whether to mark it ready"
  [ "$current" = "$head" ] ||
    die "PR #$pr's head is now $current, not $head: check CI for the new head (and, for a merge on a clean review, get a clean review of it) first"
  [ "$mergeable" != CONFLICTING ] || die "PR #$pr conflicts with its base branch"
  [ "$mergeable" != UNKNOWN ] || note "GitHub still hasn't worked out whether PR #$pr conflicts; the merge itself will refuse if it does"

  # 2. The subject, read in a call of its own.
  local subject body title
  if [ "$method" = squash ]; then
    title=$(gh pr view "$pr" --json title --jq .title) ||
      die "couldn't read PR #$pr's title, so there's no subject to merge with"
    [ -n "$title" ] || die "PR #$pr's title came out empty; GitHub would fall back to its default subject"
    subject="$title (#$pr)"
  else
    subject=$(gh pr view "$pr" --json title,number,headRefName --jq "$subject_format") ||
      die "couldn't read the subject with --subject-format"
  fi
  [ -n "$subject" ] || die "the subject came out empty; GitHub would fall back to its default subject"
  case "$subject" in *$'\n'*) die "the subject came out as more than one line; check the subject format" ;; esac

  # 3. The body: empty or the Release-As footer under squash, a file under merge.
  if [ "$method" = squash ]; then
    body=""
    [ -z "$release_as" ] || body="Release-As: $release_as"
  else
    local tmpdir=${TMPDIR:-/tmp}
    body=$(mktemp "${tmpdir%/}/merge-body.XXXXXX") || die "couldn't make a file for the body"
    outside_worktree "$body" || die "the body file $body is inside the working tree; set TMPDIR to a folder outside it"
    # The redirect empties the file before gh runs, so a failed read leaves it empty: stop then.
    gh pr view "$pr" --json title,number,headRefName --jq "$body_format" >"$body" ||
      die "couldn't read the body with --body-format; don't merge with $body"
    [ -z "$release_as" ] || printf '\nRelease-As: %s\n' "$release_as" >>"$body"
  fi

  # 4. Under squash with --delete-branch: gh deletes the local branch with `git branch -D`, so a
  # commit made after the PR's last pushed head would be lost.
  if [ "$delete_branch" = yes ] && git rev-parse --verify --quiet "refs/heads/$branch" >/dev/null; then
    git fetch --quiet origin "pull/$pr/head" ||
      die "git fetch origin pull/$pr/head failed, so the local branch $branch can't be checked; don't pass --delete-branch"
    local extra
    extra=$(git log --oneline "$head..refs/heads/$branch") ||
      die "git log $head..$branch failed, so the local branch can't be checked; don't pass --delete-branch"
    if [ -n "$extra" ]; then
      printf '%s\n' "$extra" >&2
      die "the local branch $branch has the commits above after the PR's head; gh's --delete-branch would delete them, so don't pass it until the user decides"
    fi
  fi

  note "subject: $subject"
  [ "$method" = squash ] || note "body file: $body"
  note "run the command below as its own Bash call, exactly as printed:"
  build_command "$pr" "$method" "$head" "$subject" "$body" "$delete_branch"
}

if [ "${BASH_SOURCE[0]}" = "$0" ]; then
  main "$@"
fi
