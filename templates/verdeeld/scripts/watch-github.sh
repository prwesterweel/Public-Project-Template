#!/usr/bin/env bash
# Wait until an issue or PR of this repo changes, then exit (template: distributed model, docs/werkmodel/verdeeld.md §7).
# The cloud architect runs this in the background; the session wakes up when it exits.
#
#   scripts/watch-github.sh [since] [interval-seconds] [max-minutes]
#     since       ISO time in UTC, e.g. 2026-11-07T10:00:00Z (default: now)
#     interval    default 300 (5 min)
#     max-minutes default 110 (a background command may run 2 h at most; restart it while work is open)
#
# Prints the changed items and a line SINCE=<time> to pass to the next run. Exit 0 = change, 3 = timeout without change.
# Uses only `gh api -X GET search/issues`, which is allowed in the cloud. Override the repo with GITHUB_REPO=owner/name.

set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
REPO="${GITHUB_REPO:-$(git -C "$ROOT" remote get-url origin | sed -E 's#\.git$##; s#.*[:/]([^/]+/[^/]+)$#\1#')}"
SINCE="${1:-$(date -u +%Y-%m-%dT%H:%M:%SZ)}"
INTERVAL="${2:-300}"
MAX_MIN="${3:-110}"
DEADLINE=$(( $(date +%s) + MAX_MIN * 60 ))

echo "Watching $REPO for issue/PR changes after $SINCE (every ${INTERVAL}s, max ${MAX_MIN} min)"

while :; do
  now="$(date -u +%Y-%m-%dT%H:%M:%SZ)"
  changes=""
  # The search API requires is:issue or is:pull-request in the query.
  for kind in issue pull-request; do
    out="$(gh api -X GET search/issues -f q="repo:$REPO is:$kind updated:>$SINCE" -f sort=updated -f per_page=30 \
      --jq '.items[] | "\(if .pull_request then "PR" else "issue" end) #\(.number)\t\(.updated_at)\t\(.state)\t\([.labels[].name] | join(","))\t\(.title)"' \
      2>&1)" || { echo "gh failed (will retry): $out" >&2; out=""; }
    [ -n "$out" ] && changes+="$out"$'\n'
  done
  if [ -n "$changes" ]; then
    printf '%s' "$changes"
    echo "SINCE=$now"
    exit 0
  fi
  if [ "$(date +%s)" -ge "$DEADLINE" ]; then
    echo "No change after ${MAX_MIN} min. Restart while work is open."
    echo "SINCE=$SINCE"
    exit 3
  fi
  sleep "$INTERVAL"
done
