#!/usr/bin/env bash
# check-env.sh: the environment checks /iwol:setup makes. Read-only.
#
# Usage:
#   bash check-env.sh
#       bd, python3, gh and origin, the worktree ignore rule, the plugin settings, which config
#       files exist, the review workflow callers, what bd init wrote (its git hooks and the
#       core.hooksPath pointing at them among it), whether .beads/config.yaml pins Dolt auto-push
#       off, and local skill or agent copies.
#   bash check-env.sh --review [--secret NAME]... [--variable NAME]... [--runner-variable NAME]...
#       The public review workflow's facts: the secret and variable names set for this repository
#       (names only, never values), its visibility, and the review bot's logins from PR history.
#       Each NAME given is then checked as set or missing; --runner-variable is a variable the
#       runner hosts keep up to date, which the user doesn't set by hand.
#
# Run it from inside the repository. It changes nothing: no file, no git state, nothing on GitHub.
# Each line reads "<status> <check>: <detail>", where status is one of
#   pass     the check holds
#   fail     it doesn't, and the detail says what to do
#   n/a      it doesn't apply here, and the detail says why
#   unknown  it couldn't be read; say which, rather than calling the thing missing
#   info     a fact the skill uses, not a check
# Exit status: 0 with no fail line, 1 with one or more, 2 for a usage error.
#
# Needs only git, gh (its built-in --jq, no jq binary), bd and POSIX tools; runs on bash 3.2.

set -euo pipefail

usage() { sed -n '2,25p' "$0" | sed 's/^# \{0,1\}//'; }

review=0
secrets=()
variables=()
runner_variables=()
while [ $# -gt 0 ]; do
  case "$1" in
    --review) review=1 ;;
    --secret|--variable|--runner-variable)
      if [ $# -lt 2 ] || [ -z "$2" ]; then echo "check-env.sh: $1 needs a name" >&2; usage >&2; exit 2; fi
      case "$1" in
        --secret) secrets+=("$2") ;;
        --variable) variables+=("$2") ;;
        --runner-variable) runner_variables+=("$2") ;;
      esac
      shift ;;
    -h|--help) usage; exit 0 ;;
    *) echo "check-env.sh: unknown argument: $1" >&2; usage >&2; exit 2 ;;
  esac
  shift
done
if [ "$review" = 0 ] && [ $(( ${#secrets[@]} + ${#variables[@]} + ${#runner_variables[@]} )) -gt 0 ]; then
  echo "check-env.sh: --secret, --variable and --runner-variable go with --review" >&2
  exit 2
fi

failed=0
say() {
  printf '%-7s %s: %s\n' "$1" "$2" "$3"
  if [ "$1" = fail ]; then failed=1; fi
}

# True when text $1 has a line matching the extended regex $2. Reads a here-string, not a pipe, so
# grep -q stopping early can't fail the producer under pipefail.
matches() { grep -Eq -- "$2" <<<"$1"; }

if ! top=$(git rev-parse --show-toplevel 2>/dev/null); then
  say fail "git repository" "not inside a git work tree; run /iwol:setup from inside the repository"
  exit 1
fi
cd "$top"

# Prints the JSON text of the first value whose key is $1 in file $2, at any depth: an object or
# array with its brackets, or a scalar. A text check, not a JSON parser: it doesn't validate.
json_value() {
  awk -v key="$1" '
    function value(s, k,    i, n, c, depth, instr, esc, start) {
      if (!match(s, "\"" k "\"[ \t\r\n]*:")) return ""
      i = RSTART + RLENGTH; n = length(s)
      while (i <= n && substr(s, i, 1) ~ /[ \t\r\n]/) i++
      start = i; c = substr(s, i, 1)
      if (c != "{" && c != "[") {
        while (i <= n && substr(s, i, 1) !~ /[],}\n]/) i++
        return substr(s, start, i - start)
      }
      depth = 0; instr = 0; esc = 0
      for (; i <= n; i++) {
        c = substr(s, i, 1)
        if (instr) {
          if (esc) esc = 0; else if (c == "\\") esc = 1; else if (c == "\"") instr = 0
          continue
        }
        if (c == "\"") instr = 1
        else if (c == "{" || c == "[") depth++
        else if (c == "}" || c == "]") { depth--; if (depth == 0) return substr(s, start, i - start + 1) }
      }
      return substr(s, start)
    }
    { s = s $0 "\n" }
    END { printf "%s", value(s, key) }
  ' "$2"
}

# Prints path $1 with its folder's symlinks resolved, or fails when that folder doesn't exist.
canonical() {
  local d
  d=$(cd "$(dirname "$1")" 2>/dev/null && pwd -P) || return 1
  printf '%s/%s\n' "$d" "$(basename "$1")"
}

# The repository's common git directory as an absolute path, or nothing when it can't be found.
# Made absolute with cd and pwd, since git rev-parse --path-format=absolute needs git 2.31, and an
# older git prints that flag back and exits 0.
common_dir() {
  local d
  d=$(git rev-parse --git-common-dir 2>/dev/null) || return 0
  (cd "$d" 2>/dev/null && pwd -P) || true
}

# True when core.hooksPath value $1 names this repository's .beads/hooks: relative, or as an
# absolute path into the main checkout, where bd init stores it, this worktree or worktree $2.
bd_hooks_path() {
  local v=${1%/} main base
  case "$v" in .beads/hooks|./.beads/hooks) return 0 ;; esac
  main=$(common_dir)
  main=${main%/.git}
  for base in "$main" "$top" "${2:-}"; do
    [ -n "$base" ] || continue
    [ "$v" = "$base/.beads/hooks" ] && return 0
    if [ -n "$(canonical "$v" || true)" ] && [ "$(canonical "$v" || true)" = "$(canonical "$base/.beads/hooks" || true)" ]; then
      return 0
    fi
  done
  return 1
}

# Prints how YAML file $1 sets dolt.auto-push, either as a nested dolt: mapping or as a flat
# dolt.auto-push: key: off (false), value:<the value>, no-key (a dolt: mapping without it), inline
# (dolt: with an inline value, such as a flow mapping), or no-dolt. A text check, not a YAML parser.
dolt_auto_push() {
  awk '
    function clean(s) {
      sub(/^[^:]*:[ \t]*/, "", s); sub(/[ \t]+#.*$/, "", s); sub(/[ \t\r]+$/, "", s)
      gsub(/^["\047]|["\047]$/, "", s)
      return s
    }
    /^dolt\.auto-push[ \t]*:/ { v = clean($0); next }
    /^dolt[ \t]*:[ \t]*(#.*)?\r?$/ { dolt = 1; indolt = 1; next }
    /^dolt[ \t]*:/ { inline = 1; next }
    /^[^ \t#\r]/ { indolt = 0 }
    indolt && /^[ \t]+auto-push[ \t]*:/ { v = clean($0) }
    END {
      if (v != "") { if (v ~ /^(false|False|FALSE)$/) print "off"; else print "value:" v }
      else if (inline) print "inline"
      else if (dolt) print "no-key"
      else print "no-dolt"
    }
  ' "$1"
}

# owner/name from a remote URL or a GitHub URL, lower-cased: scp-like, ssh:// and https:// forms.
repo_of() {
  printf '%s\n' "$1" | sed -E 's#\.git/?$##; s#/+$##; s#^.*[:/]([^/:]+/[^/:]+)$#\1#' | tr '[:upper:]' '[:lower:]'
}

# Lists the review workflow facts: the reusable workflow itself, when this is its repository, and
# every workflow with a job that calls it (comments left out).
review_callers() {
  local f uses found=0 own=0 notes
  for f in .github/workflows/*.yml .github/workflows/*.yaml; do
    [ -f "$f" ] || continue
    case "$f" in
      .github/workflows/code-review.yml|.github/workflows/claude-code-review.yml)
        # The trigger as a map key (workflow_call:), inline (on: workflow_call, on: [..., workflow_call])
        # or a YAML list item (- workflow_call).
        if grep -Eq '^[[:space:]]*workflow_call:|^on:.*workflow_call|^[[:space:]]*-[[:space:]]*workflow_call[[:space:]]*(#.*)?$' "$f"; then
          say info "review workflow's own repository" "$f is triggered by workflow_call: it is the reusable review workflow itself"
          own=1
          continue
        fi ;;
    esac
    uses=$(grep -E '^[^#]*uses:[[:space:]]*[^[:space:]]*/\.github/workflows/(claude-)?code-review\.yml' "$f" \
      | sed -E 's/^[^#]*uses:[[:space:]]*//; s/[[:space:]]+#.*$//; s/[[:space:]]+$//' | tr '\n' ' ' | sed 's/ $//' || true)
    [ -n "$uses" ] || continue
    found=1
    notes=""
    if grep -Eq '^  pick:' "$f"; then notes="$notes; has a pick job"; fi
    if grep -Eq '^[^#]*secrets:[[:space:]]*inherit' "$f"; then notes="$notes; passes secrets: inherit"; fi
    if grep -Eq '^[^#]*runs-on:.*vars\.' "$f"; then notes="$notes; reads its runner from a variable"; fi
    say info "review workflow caller" "$f uses $uses$notes"
  done
  if [ "$own" = 0 ]; then
    say info "review workflow's own repository" "no: neither code-review.yml nor claude-code-review.yml is triggered by workflow_call"
  fi
  if [ "$found" = 0 ]; then
    say info "review workflow caller" "none: no workflow in .github/workflows/ calls code-review.yml or claude-code-review.yml"
  fi
}

check_general() {
  local v line src pattern origin_fetch origin_push gh_repo enabled market hook found f name dirs files common cfg where base scope hooks_path
  # --- bd ---
  if command -v bd >/dev/null 2>&1; then
    v=$(bd --version 2>/dev/null | head -n 1 || true)
    say pass "bd installed" "${v:-bd found}"
    if bd info >/dev/null 2>&1; then
      say pass "bd database" "bd info finds this repository's database"
    else
      say fail "bd database" "bd is installed but has no database here: tell the user to run bd init in the repository"
    fi
    check_flag() { # <subcommand> <flag>
      local help
      help=$(bd "$1" --help 2>/dev/null || true)
      if matches "$help" "(^|[^[:alnum:]-])$2([^[:alnum:]-]|\$)"; then
        say pass "bd $1 $2" "listed in bd $1 --help"
      else
        say fail "bd $1 $2" "missing: tell the user to upgrade bd (an older bd passes bd info and still fails later)"
      fi
    }
    check_flag create --no-inherit-labels
    check_flag update --external-ref
    check_flag reopen --reason
    check_flag comments --json
    # A subcommand exists when its own --help shows its usage line; for an unknown nested one, bd
    # prints the parent's help and still exits 0.
    v=$(bd children --help 2>/dev/null || true)
    if matches "$v" '^  bd children( |$)'; then
      say pass "bd children" "exists"
    else
      say fail "bd children" "missing: tell the user to upgrade bd (an older bd passes bd info and still fails later)"
    fi
    v=$(bd dep add --help 2>/dev/null || true)
    if matches "$v" '^  bd dep add( |$)'; then
      say pass "bd dep add" "exists"
    else
      say fail "bd dep add" "missing: tell the user to upgrade bd (an older bd passes bd info and still fails later)"
    fi
  else
    say fail "bd installed" "bd isn't installed: point the user to the beads (bd) installation instructions; bd init can't help until it's installed"
    for name in "bd database" "bd create --no-inherit-labels" "bd update --external-ref" "bd reopen --reason" \
      "bd comments --json" "bd children" "bd dep add"; do
      say n/a "$name" "bd isn't installed"
    done
  fi

  # --- python3 ---
  if command -v python3 >/dev/null 2>&1; then
    v=$(python3 --version 2>&1 || true)
    if matches "$v" '^Python (3\.([89]|[1-9][0-9])|[4-9])'; then
      say pass "python3 3.8 or later" "$v"
    else
      say fail "python3 3.8 or later" "found ${v:-no version}: report it as missing but not blocking; /iwol:beads-decompose-plan and /iwol:beads-summarize-and-test then check plan coverage by reading instead of with their bundled script"
    fi
  else
    say fail "python3 3.8 or later" "not found: report it as missing but not blocking; /iwol:beads-decompose-plan and /iwol:beads-summarize-and-test then check plan coverage by reading instead of with their bundled script"
  fi

  # --- gh and origin ---
  origin_fetch=$(git remote get-url origin 2>/dev/null || true)
  origin_push=$(git remote get-url --push origin 2>/dev/null || true)
  if command -v gh >/dev/null 2>&1; then
    say pass "gh installed" "$(gh --version 2>/dev/null | head -n 1 || true)"
    if gh auth status >/dev/null 2>&1; then
      say pass "gh signed in" "gh auth status succeeds"
    else
      say fail "gh signed in" "gh auth status fails: tell the user to run gh auth login"
    fi
    if [ -z "$origin_fetch" ]; then
      say n/a "GitHub repository" "no origin remote, so there's no GitHub repository to ask"
      say n/a "gh and origin match" "no origin remote"
    elif gh_repo=$(gh repo view --json nameWithOwner --jq .nameWithOwner 2>/dev/null) && [ -n "$gh_repo" ]; then
      say pass "GitHub repository" "$gh_repo"
      if [ "$(repo_of "$origin_fetch")" = "$(repo_of "$gh_repo")" ] && [ "$(repo_of "$origin_push")" = "$(repo_of "$gh_repo")" ]; then
        say pass "gh and origin match" "gh's default repository is origin's fetch and push repository"
      else
        say fail "gh and origin match" "gh uses $gh_repo but origin fetches from $origin_fetch and pushes to $origin_push: stop, since the skills fetch and push through origin but call GitHub through gh's default repository"
      fi
    else
      say fail "GitHub repository" "gh repo view fails for origin ($origin_fetch): no access, or not a GitHub repository, so there's no GitHub repository to ask"
      say n/a "gh and origin match" "gh repo view fails"
    fi
  else
    say fail "gh installed" "gh isn't installed: point the user to the GitHub CLI's installation instructions"
    say n/a "gh signed in" "gh isn't installed"
    say n/a "GitHub repository" "gh isn't installed, so there's no GitHub repository to ask"
    say n/a "gh and origin match" "gh isn't installed"
  fi

  # --- the worktree ignore rule ---
  line=$(git check-ignore --no-index -v .claude/worktrees/probe 2>/dev/null || true)
  src=${line%%:*}
  pattern=$(printf '%s\n' "$line" | cut -f1 | cut -d: -f3-)
  if [ -z "$line" ] || [ "${pattern#!}" != "$pattern" ]; then
    say fail "worktree ignore rule" ".claude/worktrees/ isn't ignored: offer to add .claude/worktrees/ to .gitignore"
  elif [ "$(basename "$src")" = .gitignore ] && git ls-files --error-unmatch -- "$src" >/dev/null 2>&1; then
    say pass "worktree ignore rule" "$src ignores .claude/worktrees/ ($pattern)"
  else
    say fail "worktree ignore rule" "only $src ignores .claude/worktrees/, and fresh clones don't have it: offer to add .claude/worktrees/ to .gitignore"
  fi

  # --- plugin settings (text checks: read the file itself before proposing a change) ---
  if [ -f .claude/settings.json ]; then
    enabled=$(json_value enabledPlugins .claude/settings.json)
    if matches "$enabled" '"iwol@iwol"[[:space:]]*:[[:space:]]*true'; then
      say pass "plugin enabled" ".claude/settings.json has \"iwol@iwol\": true in enabledPlugins"
    else
      say fail "plugin enabled" ".claude/settings.json doesn't enable iwol@iwol: propose merging \"iwol@iwol\": true into its enabledPlugins"
    fi
    market=$(json_value extraKnownMarketplaces .claude/settings.json)
    if matches "$market" '"iwol"[[:space:]]*:'; then
      say fail "no iwol marketplace entry" ".claude/settings.json has an iwol entry in extraKnownMarketplaces: point it out and suggest removing it"
    else
      say pass "no iwol marketplace entry" "extraKnownMarketplaces has no iwol entry"
    fi
  else
    say fail "plugin enabled" "no .claude/settings.json: propose one holding only {\"enabledPlugins\": {\"iwol@iwol\": true}}"
    say n/a "no iwol marketplace entry" "no .claude/settings.json"
  fi
  if [ -f .claude/settings.local.json ]; then
    enabled=$(json_value enabledPlugins .claude/settings.local.json)
    if matches "$enabled" '"iwol@iwol"[[:space:]]*:[[:space:]]*false'; then
      say fail "plugin not turned off locally" ".claude/settings.local.json has \"iwol@iwol\": false, which turns the plugin off in this checkout only: tell the user"
    else
      say pass "plugin not turned off locally" ".claude/settings.local.json doesn't turn it off"
    fi
  else
    say n/a "plugin not turned off locally" "no .claude/settings.local.json"
  fi

  # --- config files ---
  found=""
  for f in .claude/iwol-config.md .claude/beads-config.md; do
    if [ -f "$f" ]; then found="$found $f"; fi
  done
  found=${found# }
  say info "config files" "${found:-none}"

  # --- review workflow callers ---
  review_callers

  # --- what bd init wrote ---
  found=0
  if [ -f AGENTS.md ]; then
    if grep -q '<!-- BEGIN BEADS INTEGRATION' AGENTS.md; then say info "bd init" "AGENTS.md has a BEADS INTEGRATION block"; found=1; fi
    if grep -q '<!-- BEGIN BEADS CODEX SETUP' AGENTS.md; then say info "bd init" "AGENTS.md has a BEADS CODEX SETUP block"; found=1; fi
    if grep -q '^# Agent Instructions' AGENTS.md && grep -q 'bd prime' AGENTS.md; then
      say info "bd init" "AGENTS.md has a # Agent Instructions heading and mentions bd prime"; found=1
    fi
  fi
  if [ -f CLAUDE.md ]; then
    if grep -q '<!-- BEGIN BEADS INTEGRATION' CLAUDE.md; then say info "bd init" "CLAUDE.md has a BEADS INTEGRATION block"; found=1; fi
    if grep -q '^# Project Instructions for AI Agents' CLAUDE.md; then say info "bd init" "CLAUDE.md has bd's # Project Instructions for AI Agents heading"; found=1; fi
  fi
  for f in .agents/skills/beads/SKILL.md .agents/skills/beads/agents/openai.yaml .codex/config.toml \
    .codex/hooks.json .cursor/hooks.json .cursor/rules/beads.mdc; do
    if [ -e "$f" ]; then say info "bd init" "$f exists"; found=1; fi
  done
  if [ -f .claude/settings.json ]; then
    hook=$(json_value SessionStart .claude/settings.json)
    if matches "$hook" 'bd prime'; then
      say info "bd init" ".claude/settings.json has a SessionStart hook that runs bd prime"; found=1
    fi
  fi
  # bd's git hook shims in .beads/hooks/, and core.hooksPath pointing there. A hook is bd's only
  # while it carries bd's marker: one without it is the repository's own, such as a hook whose bd
  # section an earlier cleanup removed and kept the setting for.
  for name in tracked untracked; do
    if [ "$name" = tracked ]; then
      files=$(git ls-files -- .beads/hooks)
    else
      files=$(git ls-files --others -- .beads/hooks)
    fi
    dirs=""; v=""
    for f in $files; do
      # A tracked hook deleted from the working tree but not staged, as bd hooks uninstall leaves
      # it, is judged by its index copy.
      if { [ -f "$f" ] && grep -q 'BEGIN BEADS INTEGRATION' "$f"; } ||
        { [ ! -e "$f" ] && git grep -q --cached -e 'BEGIN BEADS INTEGRATION' -- "$f"; }; then
        if [ -e "$f" ]; then dirs="$dirs $f"; else dirs="$dirs $f (deleted, not staged)"; fi
      else
        v="$v $f"
      fi
    done
    dirs=${dirs# }; v=${v# }
    if [ "$name" = tracked ]; then
      if [ -n "$dirs" ]; then say info "bd init" "git tracks hook files in .beads/hooks/ that carry bd's markers: $dirs"; found=1; fi
      if [ -n "$v" ]; then say info "beads hooks" "git tracks hook files in .beads/hooks/ without bd's markers, so the repository's own; leave them: $v"; fi
    else
      if [ -n "$dirs" ]; then say info "bd init" ".beads/hooks/ has hook files git doesn't track that carry bd's markers: $dirs"; found=1; fi
      if [ -n "$v" ]; then say info "beads hooks" ".beads/hooks/ has hook files git doesn't track, without bd's markers, so the repository's own; leave them: $v"; fi
    fi
  done
  # core.hooksPath in each of this repository's git config files: the one the main checkout and
  # every worktree share, and each checkout's own config.worktree, where a value overrides the
  # shared one for that checkout alone. Global and system config are the user's own.
  common=$(common_dir)
  hooks_path=""
  if [ -z "$common" ]; then say unknown "core.hooksPath" "couldn't find the repository's git directory, so its git config wasn't read"; hooks_path=unread; fi
  for cfg in "$common/config" "$common/config.worktree" "$common"/worktrees/*/config.worktree; do
    [ -f "$cfg" ] || continue
    v=$(git config --file "$cfg" --get core.hooksPath 2>/dev/null || true)
    [ -n "$v" ] || continue
    hooks_path=$v
    case "$cfg" in
      "$common/config") where="the git config the main checkout and every worktree share" ; base="" ;;
      "$common/config.worktree") where="the main checkout's own git config" ; base="" ;;
      *) base=$(sed 's#/\.git$##' "${cfg%/config.worktree}/gitdir" 2>/dev/null || true)
         where="the own git config of the worktree at ${base:-an unknown path}" ;;
    esac
    if bd_hooks_path "$v" "$base"; then
      # The folder the setting names, which a relative value takes from the checkout it runs in.
      case "$v" in /*) f=$v ;; *) f="${base:-$top}/$v" ;; esac
      if [ ! -d "$f" ]; then
        say info "bd init" "core.hooksPath in $cfg, $where, points at bd's .beads/hooks, which doesn't exist: $v"; found=1
      elif [ -z "$(ls -A "$f" 2>/dev/null)" ]; then
        say info "bd init" "core.hooksPath in $cfg, $where, points at bd's .beads/hooks, which is empty: $v"; found=1
      elif grep -rqs 'BEGIN BEADS INTEGRATION' "$f"; then
        say info "bd init" "core.hooksPath in $cfg, $where, points at bd's .beads/hooks: $v"; found=1
      else
        say info "core.hooksPath" "$v in $cfg, $where: no hook in that .beads/hooks carries bd's markers, so it serves the repository's own hooks; leave it"
      fi
    else
      say info "core.hooksPath" "$v in $cfg, $where: not this repository's .beads/hooks, so the user's own; leave it"
    fi
  done
  for scope in global system; do
    v=$(git config --"$scope" --get core.hooksPath 2>/dev/null || true)
    [ -n "$v" ] || continue
    hooks_path=$v
    say info "core.hooksPath" "$v in the $scope git config: the user's own, outside this repository; leave it"
  done
  if [ -z "$hooks_path" ]; then say info "core.hooksPath" "not set"; fi
  if [ "$found" = 0 ]; then say info "bd init" "nothing found"; fi

  # --- Dolt auto-push pinned off ---
  if [ -f .beads/config.yaml ]; then
    v=$(dolt_auto_push .beads/config.yaml)
    if [ -n "$(tail -c 1 .beads/config.yaml)" ]; then
      line=" (the file doesn't end in a newline: add one before appending)"
    else
      line=""
    fi
    case "$v" in
      off) say pass "bd auto-push off" ".beads/config.yaml sets dolt.auto-push to false" ;;
      no-dolt) say fail "bd auto-push off" ".beads/config.yaml has no dolt: mapping: propose appending a top-level dolt: block with auto-push: false$line" ;;
      no-key) say fail "bd auto-push off" ".beads/config.yaml has a dolt: mapping without auto-push: propose adding auto-push: false under it" ;;
      inline) say unknown "bd auto-push off" ".beads/config.yaml writes dolt: as an inline value; read it, and propose auto-push: false in it by hand" ;;
      *) say fail "bd auto-push off" ".beads/config.yaml sets dolt.auto-push to ${v#value:}: propose setting it to false" ;;
    esac
  else
    say n/a "bd auto-push off" "no .beads/config.yaml: bd init hasn't run here, and the next /iwol:setup checks it"
  fi

  # --- local skill and agent copies ---
  dirs=""
  for f in .claude/skills/*/; do
    [ -d "$f" ] || continue
    name=${f%/}; name=${name##*/}
    dirs="$dirs $name"
  done
  dirs=${dirs# }
  say info "local skills in .claude/skills/" "${dirs:-none}"
  files=""
  for f in .claude/agents/*.md; do
    [ -f "$f" ] || continue
    files="$files ${f##*/}"
  done
  files=${files# }
  say info "local agents in .claude/agents/" "${files:-none}"
}

# Prints the names in one list as an info line, or an unknown line when the call is refused.
# Sets $names to the space-separated names.
read_names() { # <label> <gh command...>
  local label=$1 out
  shift
  if out=$("$@" 2>&1); then
    names=$(printf '%s\n' "$out" | sed '/^$/d' | sort -u | tr '\n' ' ' | sed 's/ $//')
    say info "$label" "${names:-none}"
    return 0
  fi
  names=""
  say unknown "$label" "couldn't read the list ($(printf '%s' "$out" | tail -n 1)): say which list couldn't be read instead of calling its names missing"
  return 1
}

has_name() { # <name> <space-separated list>
  case " $2 " in *" $1 "*) return 0 ;; esac
  return 1
}

# Like read_names, for an organisation list. A repository owned by a user account has none: the
# owner's type says so, and GitHub answers HTTP 422 for one it couldn't tell. Either way the list is
# empty, not unreadable. Sets $names; returns 1 only when the list really couldn't be read.
read_org_names() { # <label> <owner type> <endpoint> <jq>
  local label=$1 owner_type=$2 out
  names=""
  if [ "$owner_type" = User ]; then
    say n/a "$label" "the repository belongs to a user account, which has no organisation secrets or variables"
    return 0
  fi
  if out=$(gh api "$3" --jq "$4" 2>&1); then
    names=$(printf '%s\n' "$out" | sed '/^$/d' | sort -u | tr '\n' ' ' | sed 's/ $//')
    say info "$label" "${names:-none}"
    return 0
  fi
  case "$out" in
    *"HTTP 422"*)
      say n/a "$label" "GitHub answers that the repository has none (HTTP 422), as for one a user account owns"
      return 0 ;;
  esac
  say unknown "$label" "couldn't read the list ($(printf '%s' "$out" | tail -n 1)): say which list couldn't be read instead of calling its names missing"
  return 1
}

check_review() {
  local repo_secrets="" repo_vars="" org_secrets="" org_vars="" ok_rs=1 ok_rv=1 ok_os=1 ok_ov=1 owner_type vis bots name where
  if ! command -v gh >/dev/null 2>&1 || ! gh repo view --json nameWithOwner >/dev/null 2>&1; then
    say n/a "review secrets" "no GitHub repository to ask (no gh, no origin, or gh repo view fails): check none, and say so"
    return 0
  fi
  # Names only, never values: a plain `gh variable list` prints values too, so every list asks for
  # the name field alone.
  if read_names "repository secrets" gh secret list --json name --jq '.[].name'; then repo_secrets=$names; else ok_rs=0; fi
  if read_names "repository variables" gh variable list --json name --jq '.[].name'; then repo_vars=$names; else ok_rv=0; fi
  owner_type=$(gh api 'repos/{owner}/{repo}' --jq .owner.type 2>/dev/null || true)
  if [ -n "$owner_type" ]; then
    say info "owner type" "$owner_type"
  else
    say unknown "owner type" "couldn't read it, so the organisation lists are read anyway"
  fi
  if read_org_names "organisation secrets shared with it" "$owner_type" \
      'repos/{owner}/{repo}/actions/organization-secrets' '.secrets[].name'; then org_secrets=$names; else ok_os=0; fi
  if read_org_names "organisation variables shared with it" "$owner_type" \
      'repos/{owner}/{repo}/actions/organization-variables' '.variables[].name'; then org_vars=$names; else ok_ov=0; fi

  if vis=$(gh repo view --json visibility --jq .visibility 2>/dev/null); then
    say info "visibility" "$vis"
  else
    say unknown "visibility" "gh repo view --json visibility failed"
  fi
  if bots=$(gh api 'repos/{owner}/{repo}/issues/comments?sort=created&direction=desc&per_page=100' \
      --jq '.[] | select(.user.type == "Bot" and (.body | contains("Reviewed head: "))) | .user.login' 2>/dev/null); then
    bots=$(printf '%s\n' "$bots" | sed '/^$/d' | sort -u | tr '\n' ' ' | sed 's/ $//')
    say info "review bot logins in PR history" "${bots:-none: no bot comment with a Reviewed head: line among the 100 newest}"
  else
    say unknown "review bot logins in PR history" "the comment lookup was refused or failed"
  fi

  for name in ${secrets[@]+"${secrets[@]}"}; do
    where=""
    if has_name "$name" "$repo_secrets"; then where="repository"; elif has_name "$name" "$org_secrets"; then where="organisation"; fi
    if [ -n "$where" ]; then
      say pass "secret $name" "set ($where)"
    elif [ "$ok_rs" = 1 ] && [ "$ok_os" = 1 ]; then
      say fail "secret $name" "not set: the user runs gh secret set $name, which prompts for the value"
    else
      say unknown "secret $name" "not in the lists that could be read; a list couldn't be read, so don't call it missing"
    fi
  done
  for name in ${variables[@]+"${variables[@]}"} ${runner_variables[@]+"${runner_variables[@]}"}; do
    where=""
    if has_name "$name" "$repo_vars"; then where="repository"; elif has_name "$name" "$org_vars"; then where="organisation"; fi
    if [ -n "$where" ]; then
      say pass "variable $name" "set ($where)"
    elif [ "$ok_rv" = 0 ] || [ "$ok_ov" = 0 ]; then
      say unknown "variable $name" "not in the lists that could be read; a list couldn't be read, so don't call it missing"
    elif has_name "$name" "${runner_variables[*]+${runner_variables[*]}}"; then
      say fail "variable $name" "not set, so the review runs on the GitHub-hosted runner the stub names after the last ||: the runner hosts write it, so give no command and point the user at their runners' setup"
    elif [ "$name" = REVIEW_APP_CLIENT_ID ]; then
      say fail "variable $name" "not set: the user runs gh variable set REVIEW_APP_CLIENT_ID --body <the review app's client ID>"
    else
      say fail "variable $name" "not set: the user runs gh variable set $name --body <its value>"
    fi
  done
}

if [ "$review" = 1 ]; then
  check_review
else
  check_general
fi
exit "$failed"
