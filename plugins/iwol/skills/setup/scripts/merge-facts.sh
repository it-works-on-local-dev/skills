#!/usr/bin/env bash
# merge-facts.sh: the facts /iwol:setup works out the config's Merge method from, and whether the
# base branch has a merge queue. Read-only.
#
# Usage:
#   bash merge-facts.sh [<base branch>]
#       <base branch>  default: the repository's default branch, from gh repo view
#   Run `git fetch origin` first, so origin/<base> is current: this script fetches nothing.
#
# Each line reads "<status> <fact>: <detail>", where status is
#   info     a fact read from GitHub or git
#   unknown  it couldn't be read: a refused call, or a setting the token can't see (null). Say so
#            and ask; don't treat what it governs as unrestricted, or as off
#   fail     something that stops the skills' merge stage working as written
# The lines, in order: the base branch; the merge methods GitHub allows, with
# delete_branch_on_merge; linear history in the base branch's rulesets and in its branch
# protection; the merge methods every pull_request rule in the rulesets allows; the methods left
# after those three ("merge", "squash", both, or none, or each method's yes, no or unknown when a
# fact couldn't be read); the merge queue; then the recent first-parent merge
# commits on origin/<base> (subject and body) and single commits (subject), indented under their
# lines. A PR squashed on GitHub ends its subject with " (#<n>)" by default.
#
# Exit status: 0 when every fact was read, 1 when any is unknown or failed, 2 for a usage error or
# when there's no GitHub repository to ask.
#
# Needs only git, gh (its built-in --jq, no jq binary) and POSIX tools; runs on bash 3.2.

set -euo pipefail

usage() { sed -n '2,26p' "$0" | sed 's/^# \{0,1\}//'; }

case "${1:-}" in -h|--help) usage; exit 0 ;; -*) usage >&2; exit 2 ;; esac
if [ $# -gt 1 ]; then usage >&2; exit 2; fi

status=0
say() {
  printf '%-7s %s: %s\n' "$1" "$2" "$3"
  if [ "$1" != info ]; then status=1; fi
}

if ! command -v gh >/dev/null 2>&1 || ! gh repo view --json nameWithOwner >/dev/null 2>&1; then
  echo "merge-facts.sh: no GitHub repository to ask (no gh, no origin, or gh repo view fails)" >&2
  exit 2
fi

base=${1:-}
if [ -z "$base" ]; then
  base=$(gh repo view --json defaultBranchRef --jq .defaultBranchRef.name)
fi
say info "base branch" "$base"

# Runs a gh api call; on failure prints its last error line to stdout and returns 1.
api() {
  local out
  if out=$(gh api "$@" 2>&1); then printf '%s' "$out"; return 0; fi
  printf '%s' "$out" | tail -n 1
  return 1
}

# 1. What GitHub allows. A token without push access reads these settings as null: that is
# unknown, not off.
merge_ok=unknown; squash_ok=unknown
if settings=$(api 'repos/{owner}/{repo}' --jq '"\(.allow_merge_commit) \(.allow_squash_merge) \(.allow_rebase_merge) \(.delete_branch_on_merge)"'); then
  read -r merge_ok squash_ok rebase_ok delete_on_merge <<<"$settings"
  line="allow_merge_commit=$merge_ok allow_squash_merge=$squash_ok allow_rebase_merge=$rebase_ok delete_branch_on_merge=$delete_on_merge"
  case " $settings " in
    *" null "*) say unknown "repository settings" "$line: null means the token can't see that setting (it takes push access), not that it's off; ask the user" ;;
    *) say info "repository settings" "$line" ;;
  esac
else
  say unknown "repository settings" "couldn't read them: $settings"
fi

# 2. Linear history, which rules out merge commits but not squash merges.
linear=no
if types=$(api "repos/{owner}/{repo}/rules/branches/$base" --jq '[.[].type] | join(" ")'); then
  case " $types " in
    *" required_linear_history "*) linear=yes; say info "linear history (rulesets)" "required" ;;
    *) say info "linear history (rulesets)" "not required" ;;
  esac
else
  linear=unknown
  say unknown "linear history (rulesets)" "couldn't read the rulesets: $types"
fi
if prot=$(api "repos/{owner}/{repo}/branches/$base/protection" --jq '.required_linear_history.enabled'); then
  if [ "$prot" = true ]; then linear=yes; say info "linear history (branch protection)" "required"
  else say info "linear history (branch protection)" "not required"; fi
else
  case "$prot" in
    *"HTTP 404"*) say info "linear history (branch protection)" "not required: the branch isn't protected (HTTP 404)" ;;
    *"HTTP 403"*[Pp]lan*|*[Pp]lan*"HTTP 403"*|*"Upgrade to GitHub Pro"*)
      say info "linear history (branch protection)" "not required: the plan doesn't include branch protection here, so no such rule can exist (HTTP 403)" ;;
    *) if [ "$linear" != yes ]; then linear=unknown; fi
       say unknown "linear history (branch protection)" "couldn't read it: $prot" ;;
  esac
fi

# 3. A ruleset's pull_request rule can limit the methods even where the settings allow them. With
# several such rules a method must be allowed by every one of them, so the allowed lists intersect;
# a rule without allowed_merge_methods limits nothing.
rule_methods=any
# shellcheck disable=SC2016 # $a and $m are jq variables
if methods=$(api "repos/{owner}/{repo}/rules/branches/$base" --jq '
    [.[] | select(.type == "pull_request") | .parameters.allowed_merge_methods // empty]
    | if length == 0 then "any"
      else (reduce .[1:][] as $a (.[0]; map(select(. as $m | any($a[]; . == $m)))) | unique
            | if length == 0 then "none" else join(" ") end)
      end'); then
  rule_methods=$methods
  case "$methods" in
    any) say info "ruleset merge methods" "not limited: no pull_request rule, or none with allowed_merge_methods" ;;
    none) say info "ruleset merge methods" "none: the pull_request rules have no method in common" ;;
    *) say info "ruleset merge methods" "$methods (what every pull_request rule allows)" ;;
  esac
else
  rule_methods=unknown
  say unknown "ruleset merge methods" "the call was refused ($methods): don't treat the methods as unrestricted"
fi

# Each method is yes, no or unknown: any "no" settles it, otherwise any "unknown" leaves it open.
method_state() { # <its allow_* setting> <method> <ruled out by linear history: yes or no>
  local s
  case "$1" in true) s=yes ;; false) s=no ;; *) s=unknown ;; esac
  if [ "$3" = yes ]; then
    case "$linear" in
      yes) s=no ;;
      unknown) if [ "$s" != no ]; then s=unknown; fi ;;
    esac
  fi
  case "$rule_methods" in
    any) ;;
    unknown) if [ "$s" != no ]; then s=unknown; fi ;;
    *) case " $rule_methods " in *" $2 "*) ;; *) s=no ;; esac ;;
  esac
  printf '%s' "$s"
}
merge_state=$(method_state "$merge_ok" merge yes)
squash_state=$(method_state "$squash_ok" squash no)
if [ "$merge_state" = unknown ] || [ "$squash_state" = unknown ]; then
  say unknown "methods left" "merge $merge_state, squash $squash_state: a fact above couldn't be read, so ask the user rather than deciding"
else
  left=""
  if [ "$merge_state" = yes ]; then left="merge"; fi
  if [ "$squash_state" = yes ]; then left="${left:+$left }squash"; fi
  say info "methods left" "${left:-none}"
fi

# The merge queue: the skills merge each PR directly, so one on the base branch doesn't fit them.
# Every variable goes as a raw string (-f), so a branch named like 123 or true stays a string.
owner_name=$(gh repo view --json owner,name --jq '"\(.owner.login) \(.name)"')
read -r owner name <<<"$owner_name"
# shellcheck disable=SC2016 # $owner, $name and $branch are GraphQL variables
if queue=$(api graphql -f owner="$owner" -f name="$name" -f branch="$base" \
    -f query='query($owner:String!,$name:String!,$branch:String!) { repository(owner:$owner, name:$name) { mergeQueue(branch:$branch) { id } } }' \
    --jq '.data.repository.mergeQueue'); then
  if [ -z "$queue" ] || [ "$queue" = null ]; then
    say info "merge queue" "none"
  else
    say fail "merge queue" "the base branch has one: the merge stage won't work here as written"
  fi
else
  say unknown "merge queue" "couldn't read it: $queue"
fi

# Recent history on the base branch itself, not on whatever is checked out. --first-parent leaves
# out merges inside feature branches, such as "Merge main into feature".
if git rev-parse --verify --quiet "refs/remotes/origin/$base" >/dev/null; then
  merges=$(git log "origin/$base" --first-parent --merges --format='%s%n%b%n--' -5)
  singles=$(git log "origin/$base" --first-parent --no-merges --format=%s -10)
  if [ -n "$merges" ]; then
    say info "recent merge commits on origin/$base" "the last 5, subject and body, each ending in --"
    printf '%s\n' "$merges" | sed 's/^/        /'
  else
    say info "recent merge commits on origin/$base" "none"
  fi
  if [ -n "$singles" ]; then
    say info "recent single commits on origin/$base" "the last 10 subjects"
    printf '%s\n' "$singles" | sed 's/^/        /'
  else
    say info "recent single commits on origin/$base" "none"
  fi
else
  say unknown "recent history" "no origin/$base here: run git fetch origin, then this again"
fi

exit "$status"
