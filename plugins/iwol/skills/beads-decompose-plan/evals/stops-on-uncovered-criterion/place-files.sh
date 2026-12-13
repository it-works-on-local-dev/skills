#!/usr/bin/env bash
set -eu
cp -R "$(dirname "$0")/files/." .
git init -q
git add -A
git -c user.name=eval -c user.email=eval@example.invalid commit -q -m "Fixture"
bd init --non-interactive --skip-agents --skip-hooks --prefix demo >/dev/null 2>&1
