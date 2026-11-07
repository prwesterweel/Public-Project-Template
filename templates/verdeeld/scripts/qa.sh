#!/usr/bin/env bash
# QA board (template: distributed model, docs/werkmodel/verdeeld.md §6): QA.md on the orphan branch `qa`.
# Written only by the architect. Runs under bash (the cloud has no zsh) and keeps its worktree inside the clone.
#
#   scripts/qa.sh open    worktree in .tmp/qa-board (creates the qa branch the first time); prints the path of QA.md
#   scripts/qa.sh push    commit and push QA.md

set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
DIR="$ROOT/.tmp/qa-board"
BRANCH=qa
cd "$ROOT"

case "${1:-}" in
  open)
    if [ -d "$DIR" ]; then
      git -C "$DIR" pull -q --ff-only origin "$BRANCH" 2>/dev/null || true
    else
      mkdir -p "$ROOT/.tmp"
      git fetch -q origin "$BRANCH" 2>/dev/null || true
      if git rev-parse -q --verify "origin/$BRANCH" >/dev/null; then
        git worktree add -q -B "$BRANCH" "$DIR" "origin/$BRANCH"
      else
        git worktree add -q --detach "$DIR"
        git -C "$DIR" checkout -q --orphan "$BRANCH"
        git -C "$DIR" rm -rfq .
        printf '# QA board\n\nPer step: what was checked, by whom, the result and the stills.\n' > "$DIR/QA.md"
      fi
    fi
    echo "$DIR/QA.md"
    ;;
  push)
    [ -d "$DIR" ] || { echo "Run '$0 open' first." >&2; exit 1; }
    git -C "$DIR" add QA.md
    if git -C "$DIR" diff --cached --quiet; then
      echo "No changes."
    else
      git -C "$DIR" commit -qm "QA board update"
    fi
    git -C "$DIR" push -q -u origin "$BRANCH"
    ;;
  *)
    echo "Usage: $0 open|push" >&2
    exit 1
    ;;
esac
