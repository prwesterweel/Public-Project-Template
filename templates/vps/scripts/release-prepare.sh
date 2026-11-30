#!/usr/bin/env bash
# Prepare a release (template: VPS route, see docs/hosting/vps-docker.md): tests + fast-forward + push of a deploy branch. NOT as root.
#
#   scripts/release-prepare.sh staging [sha]      sha defaults to origin/main         (claude or the owner)
#   scripts/release-prepare.sh production [sha]   sha defaults to origin/staging      (the owner)
#
# Refuses on: dirty working tree, sha not on origin/main, no app change, no fast-forward, red tests, and for
# production a sha that is not origin/staging. Never force-pushes. Asks for confirmation; production requires
# typing "akkoord opdrachtgever". Deploys nothing: afterwards run `sudo ${HM_RELEASE} ${PROJECT} staging`, or for production
# (the owner) `sudo ${HM_RELEASE} ${PROJECT} production <sha from the review message>` (the VPS-Host-manager's app contract).
# Only for apps with a staging/production branch; an app that releases `main` does not need this script.

set -euo pipefail

# TEMPLATE: set the app name (as in deploy/app.json), the release script of the VPS-Host-manager, and the paths
# that end up in the app image.
PROJECT={{project}}
HM_RELEASE={{hm}}-release

# Files that end up in the app image (built with the approved deploy/Dockerfile at the VPS-Host-manager).
APP_PATHS=(public/ server/ config/ scripts/lib/ package.json package-lock.json)  # TEMPLATE: adjust

die() {
  echo "release-prepare: GEWEIGERD: $*" >&2
  exit 1
}

usage() {
  echo "usage: scripts/release-prepare.sh <staging|production> [sha]" >&2
  exit 2
}

[[ $EUID -ne 0 ]] || die "do not run as root"
[[ $# -ge 1 && $# -le 2 ]] || usage
branch="$1"
case "$branch" in
  staging) default_ref=origin/main next=staging ;;
  # The sha for the release comes from the review message, not from this output.
  production) default_ref=origin/staging next="production <sha from the review message>" ;;
  *) usage ;;
esac
ref="${2:-$default_ref}"

cd "$(git rev-parse --show-toplevel)"

echo "release-prepare: git fetch origin"
git fetch --quiet --prune origin

if [[ -n "$(git status --porcelain)" ]]; then
  die "the working tree is not clean (commit or remove your changes first)"
fi

sha="$(git rev-parse --verify --quiet "${ref}^{commit}")" || die "unknown commit: $ref"
git rev-parse --verify --quiet "refs/remotes/origin/main" >/dev/null || die "origin/main does not exist"
git merge-base --is-ancestor "$sha" origin/main || die "$sha is not on origin/main"

if [[ "$branch" == production ]]; then
  # Production gets the image that runs on staging, so only the commit of origin/staging.
  staging_sha="$(git rev-parse --verify --quiet "refs/remotes/origin/staging^{commit}")" || die "origin/staging does not exist"
  [[ "$sha" == "$staging_sha" ]] || die "$sha is not origin/staging ($staging_sha); release it to staging first"
fi

if git rev-parse --verify --quiet "refs/remotes/origin/$branch" >/dev/null; then
  base="origin/$branch"
  base_sha="$(git rev-parse "$base")"
  [[ "$base_sha" != "$sha" ]] || die "origin/$branch is already at $sha (deploy it with: sudo ${HM_RELEASE} ${PROJECT} $next)"
  changed="$(git diff --name-only "$base_sha" "$sha" -- "${APP_PATHS[@]}")"
  [[ -n "$changed" ]] || die "no app change between origin/$branch and $sha (${APP_PATHS[*]})"
  git merge-base --is-ancestor "$base_sha" "$sha" || die "not a fast-forward: origin/$branch is not an ancestor of $sha"
  commits="$(git rev-list --count "$base_sha..$sha")"
else
  base=""
  changed="$(git ls-tree -r --name-only "$sha" -- "${APP_PATHS[@]}")"
  [[ -n "$changed" ]] || die "no app files in $sha (${APP_PATHS[*]})"
  commits="$(git rev-list --count "$sha")"
fi

# Run the tests on exactly this commit, in a clean export (not the working tree).
tmp="$(mktemp -d "${TMPDIR:-/tmp}/${PROJECT}-release.XXXXXX")"
trap 'rm -rf "$tmp"' EXIT
git archive "$sha" | tar -x -C "$tmp"
echo "release-prepare: npm test on $sha"
if ! (cd "$tmp" && { [[ ! -f package-lock.json ]] || npm ci --ignore-scripts --no-audit --no-fund >"$tmp/.ci.log" 2>&1; } && npm test >"$tmp/.test.log" 2>&1); then
  tail -q -n 30 "$tmp/.ci.log" "$tmp/.test.log" >&2 2>/dev/null || true
  die "tests are red on $sha"
fi
grep -E '^(# |ℹ )(tests|pass|fail) ' "$tmp/.test.log" || true

echo
echo "=== Release to $branch ==="
if [[ -n "$base" ]]; then
  echo "from:    $base ($(git rev-parse --short "$base"))"
else
  echo "from:    (new branch $branch)"
fi
echo "to:      $(git log -1 --format='%h %s' "$sha")"
echo "commits: $commits"
echo "changed app files:"
while IFS= read -r f; do echo "  $f"; done <<<"$changed"
echo

if [[ "$branch" == "production" ]]; then
  expected="akkoord opdrachtgever"
  printf 'Type "%s" to release to production: ' "$expected"
else
  expected="ja"
  printf 'Type "%s" to release to staging: ' "$expected"
fi
answer=""
IFS= read -r answer || true
[[ "$answer" == "$expected" ]] || die "not confirmed"

# Fast-forward only: no --force. Creates the branch on origin if it does not exist yet.
git push origin "$sha:refs/heads/$branch"
echo "release-prepare: origin/$branch is now at $(git rev-parse --short "$sha")"
echo "release-prepare: next: sudo ${HM_RELEASE} ${PROJECT} $next"
