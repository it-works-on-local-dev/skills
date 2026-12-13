#!/usr/bin/env bash
# Builds one tested wave whose code falls short of the plan: the over-limit 413 carries no message.
#
# PIPELINE=old builds the wave the way the plugin's earlier decomposition wrote one: the plan's outcomes as
# prose in the epic, with no numbered criteria and no covers: labels. Use it for an old-skill baseline, so
# the baseline isn't handed a format it never produced. The default is the current format.
set -eu
cp -R "$(dirname "$0")/files/." .
git init -q
git add -A
git -c user.name=eval -c user.email=eval@example.invalid commit -q -m "Fixture"
bd init --non-interactive --skip-agents --skip-hooks --prefix demo >/dev/null 2>&1

if [ "${PIPELINE:-new}" = old ]; then
  labels="agent:sonnet,effort:medium,code-change"
  epic='The orders page lists a signed-in user'"'"'s orders but gives them no way to take them out of the app, and support has asked for a CSV download.

This epic adds it in one wave:

- An export endpoint, `GET /api/orders/export`, that returns the signed-in user'"'"'s orders as CSV with a header row. An export of more than 10,000 orders is refused with a 413 and a message asking the user to narrow the date range.'
else
  labels="agent:sonnet,effort:medium,code-change,covers:AC-1,covers:AC-2"
  epic='Let signed-in users download their orders as CSV.

## Acceptance criteria
- AC-1 — `GET /api/orders/export` returns the signed-in user'"'"'s orders as CSV with a header row. Check: test
- AC-2 — Exporting more than 10,000 orders returns a 413 with a message asking the user to narrow the date range. Check: test'
fi

bd create "Add CSV export to the orders page" --id demo-1 -t epic -d "$epic" >/dev/null
bd create "Wave 1 — export API" -t epic --parent demo-1 --no-inherit-labels -d "The export endpoint and its limit." >/dev/null
bd create "Add the CSV export endpoint with a size limit" --parent demo-1.1 --no-inherit-labels \
  -l "$labels" \
  -d "Signed-in users have no way to get their orders out of the app. Add an endpoint that returns the signed-in user's orders as CSV, and refuse exports that are too large for one response." \
  --acceptance "GET /api/orders/export returns the signed-in user's orders as CSV with a header row. An export of more than 10,000 orders is refused with a 413." >/dev/null
bd comments add demo-1.1.1 "Files: src/api/orders.js, src/api/orders.test.js" >/dev/null
bd update demo-1.1 --status in_progress >/dev/null
bd close demo-1.1.1 --reason "Endpoint added; checks pass." >/dev/null
