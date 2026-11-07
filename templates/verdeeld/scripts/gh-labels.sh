#!/usr/bin/env bash
# Create the fixed labels of the distributed model (template: docs/werkmodel/verdeeld.md §3). Run once, locally, with gh.
#
#   scripts/gh-labels.sh <role>...      e.g.  scripts/gh-labels.sh coder 3d-artist designer researcher ciso
#
# Every <role> becomes a label agent:<role> and must match .claude/agents/<role>.md. Step labels (step:v0.x.y) are
# created by GitHub itself when an issue uses them. Safe to run again (--force updates colour and description).

set -euo pipefail
cd "$(dirname "$0")/.."
[ "$#" -gt 0 ] || { echo "Usage: $0 <role>..." >&2; exit 1; }

mk() { gh label create "$1" --color "$2" --description "$3" --force; }

for role in "$@"; do
  [ -f ".claude/agents/$role.md" ] || echo "Warning: .claude/agents/$role.md does not exist" >&2
  mk "agent:$role" 1d76db "Brief for the $role agent"
done
mk status:pause   fbca04 "Do not start, or pause; remove to start or resume"
mk status:taken   0e8a16 "Picked up by the dispatcher or the architect"
mk status:done    5319e7 "Done; the report is in the issue"
mk status:blocked d93f0b "Blocked; the reason is in the issue"
