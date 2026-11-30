#!/usr/bin/env bash
# Maakt een nieuw project aan vanuit deze template.
#   ./new-project.sh ~/Projecten/MijnProject
# Daarna: cd ~/Projecten/MijnProject && claude   — de architect start met de intake (CLAUDE.md §0).
set -euo pipefail
TEMPLATE_DIR="$(cd "$(dirname "$0")" && pwd)"
TARGET="${1:?Gebruik: $0 <doelmap>}"
if [ -e "$TARGET" ] && [ -n "$(ls -A "$TARGET" 2>/dev/null)" ]; then
  echo "Doelmap bestaat al en is niet leeg: $TARGET" >&2
  exit 1
fi
mkdir -p "$TARGET"/{.claude/agents,docs/specs,docs/adr,docs/handoffs,docs/design,docs/security,docs/research,docs/hosting,docs/ops,docs/werkmodel,docs/patronen,sourcedocs}
cp "$TEMPLATE_DIR/CLAUDE.md.template" "$TARGET/CLAUDE.md"
cp "$TEMPLATE_DIR"/.claude/agents/*.md "$TARGET/.claude/agents/"
cp "$TEMPLATE_DIR/docs/specs/_template.md" "$TARGET/docs/specs/"
cp "$TEMPLATE_DIR/docs/adr/0000-template.md" "$TARGET/docs/adr/"
cp "$TEMPLATE_DIR"/docs/handoffs/_*.md "$TARGET/docs/handoffs/"
cp "$TEMPLATE_DIR"/docs/ops/_*.md "$TARGET/docs/ops/"
cp "$TEMPLATE_DIR/docs/BACKLOG.md.template" "$TARGET/docs/BACKLOG.md"
cp "$TEMPLATE_DIR/gitignore.template" "$TARGET/.gitignore"
# Both hosting routes; the architect keeps one during the bootstrap (CLAUDE.md §0.2 step 9).
cp "$TEMPLATE_DIR"/docs/hosting/*.md "$TARGET/docs/hosting/"
# Patterns (e.g. accounts); the architect removes the ones that do not apply during the bootstrap.
cp "$TEMPLATE_DIR"/docs/patronen/*.md "$TARGET/docs/patronen/"
cp -R "$TEMPLATE_DIR/templates" "$TARGET/templates"
# Distributed model (cloud architect + local agents); removed during the bootstrap if the project works locally.
cp "$TEMPLATE_DIR"/docs/werkmodel/*.md "$TARGET/docs/werkmodel/"
install -d -m 700 "$TARGET/.secrets"
echo "Project aangemaakt in $TARGET"
echo "Start nu:  cd \"$TARGET\" && claude"
echo "De architect stelt eerst de intakevragen en richt daarna repo, docs en agents in."
