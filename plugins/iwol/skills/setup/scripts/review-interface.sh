#!/usr/bin/env bash
# review-interface.sh: the inputs and secrets the shared review workflow declares at a ref, read
# from the workflow's own repository, so a stub passes only what that ref takes. Read-only.
#
# Usage:
#   bash review-interface.sh [<ref> [<workflow file>]]
#       <ref>            the ref the stub calls, such as v2, v1, main, a tag or a SHA (default v2)
#       <workflow file>  code-review.yml (v2, the default) or claude-code-review.yml (v1)
#   bash review-interface.sh --local <path>
#       Reads a local copy instead, as in the review workflow's own repository.
#   Set REVIEW_WORKFLOW_REPO to read another repository than it-works-on-local-dev/code-review.
#
# Prints a "source:" line, then one line per input and secret:
#   input <name> (<type>): required | default: <value> | no default
#   secret <name>: required | optional
# A default of '' prints as "(empty)"; a quoted default prints as the string it holds, so the JSON
# label default of runs-on prints as "ubuntu-latest" with its double quotes.
#
# Exit status:
#   0  read
#   1  usage error
#   2  couldn't read it: no network, no access, a refused call, or a file with no workflow_call
#      interface. Nothing is known about the ref; say so.
#   3  GitHub has no such file at that ref (HTTP 404): a stub calling it there fails at startup.
#
# Needs only gh (no jq binary) and POSIX tools; runs on bash 3.2.

set -euo pipefail

usage() { sed -n '2,26p' "$0" | sed 's/^# \{0,1\}//'; }

repo=${REVIEW_WORKFLOW_REPO:-it-works-on-local-dev/code-review}
local_path=""
ref=v2
file=code-review.yml
case "${1:-}" in
  -h|--help) usage; exit 0 ;;
  --local)
    if [ $# -ne 2 ]; then usage >&2; exit 1; fi
    local_path=$2 ;;
  -*) echo "review-interface.sh: unknown option: $1" >&2; usage >&2; exit 1 ;;
  *)
    if [ $# -gt 2 ]; then usage >&2; exit 1; fi
    ref=${1:-v2}
    file=${2:-code-review.yml} ;;
esac

if [ -n "$local_path" ]; then
  if [ ! -f "$local_path" ]; then
    echo "review-interface.sh: no such file: $local_path" >&2
    exit 2
  fi
  body=$(cat "$local_path")
  source="$local_path"
else
  if ! command -v gh >/dev/null 2>&1; then
    echo "review-interface.sh: gh isn't installed, so $repo can't be read" >&2
    exit 2
  fi
  endpoint="repos/$repo/contents/.github/workflows/$file?ref=$ref"
  if ! body=$(gh api -H 'Accept: application/vnd.github.raw' "$endpoint" 2>/dev/null); then
    # Ask again for the error alone: gh prints "(HTTP 404)" when the file or the ref isn't there.
    why=$(gh api -H 'Accept: application/vnd.github.raw' "$endpoint" 2>&1 >/dev/null || true)
    case "$why" in
      *"HTTP 404"*)
        echo "review-interface.sh: $repo has no .github/workflows/$file at $ref (HTTP 404)" >&2
        exit 3 ;;
    esac
    echo "review-interface.sh: couldn't read $repo/.github/workflows/$file at $ref: $(printf '%s\n' "$why" | tail -n 1)" >&2
    exit 2
  fi
  source="$repo/.github/workflows/$file@$ref"
fi

# Walks the on: workflow_call: block by indentation. Each input or secret is a key one level
# under inputs: or secrets:, and its type, default and required are keys one level under that;
# deeper lines, such as a folded description, are skipped.
if ! interface=$(awk '
  function indent(s) { match(s, /^ */); return RLENGTH }
  function unquote(v) {
    sub(/^[ \t]+/, "", v)
    if (v ~ /^\047/) { v = substr(v, 2); sub(/\047[ \t]*(#.*)?$/, "", v); gsub(/\047\047/, "\047", v); return v }
    if (v ~ /^"/) { v = substr(v, 2); sub(/"[ \t]*(#.*)?$/, "", v); return v }
    sub(/[ \t]+#.*$/, "", v); sub(/[ \t]+$/, "", v)
    return v
  }
  function flush() {
    if (name == "") return
    if (sect == "inputs") {
      out = "input " name " (" (type == "" ? "untyped" : type) "): "
      if (required == "true") out = out "required" (hasdef ? ", default: " def : "")
      else if (hasdef) out = out "default: " (def == "" ? "(empty)" : def)
      else out = out "no default"
    } else {
      out = "secret " name ": " (required == "true" ? "required" : "optional")
    }
    print out
    name = ""
  }
  /^[ \t]*#/ || /^[ \t]*$/ { next }
  {
    ind = indent($0); line = substr($0, ind + 1)
    if (ind == 0) { flush(); in_on = (line ~ /^("on"|\047on\047|on|true):/); in_wc = 0; sect = ""; next }
    if (!in_on) next
    if (!in_wc) {
      if (line ~ /^workflow_call:/) { in_wc = 1; wc_ind = ind; sect = ""; seen = 1 }
      next
    }
    if (ind <= wc_ind) { flush(); in_wc = 0; sect = ""; next }
    if (sect == "" || ind <= sect_ind) {
      flush()
      if (line ~ /^(inputs|secrets):/) { sect = line; sub(/:.*/, "", sect); sect_ind = ind; name_ind = -1 }
      else { sect = "other"; sect_ind = ind; name_ind = -1 }
      next
    }
    if (sect == "other") next
    if (name_ind < 0) name_ind = ind
    if (ind == name_ind) {
      flush()
      name = line; sub(/:.*/, "", name)
      type = ""; def = ""; hasdef = 0; required = ""; prop_ind = -1
      next
    }
    if (ind < name_ind) next
    if (prop_ind < 0) prop_ind = ind
    if (ind != prop_ind) next
    key = line; sub(/:.*/, "", key)
    val = line; sub(/^[^:]*:/, "", val)
    if (key == "type") type = unquote(val)
    else if (key == "default") { def = unquote(val); hasdef = 1 }
    else if (key == "required") required = unquote(val)
  }
  END { flush(); if (!seen) exit 4 }
' <<<"$body"); then
  echo "review-interface.sh: $source has no on: workflow_call: block, so it isn't the reusable review workflow" >&2
  exit 2
fi
echo "source: $source"
printf '%s\n' "$interface"
