#!/usr/bin/env bash
set -euo pipefail
# =============================================================================
# Auto Patch Release Script
# =============================================================================
# Bumps patch version on every successful main build:
#   1. Reads current version from mix.exs
#   2. Bumps patch: X.Y.Z → X.Y.(Z+1)
#   3. Updates all apps/*/mix.exs
#   4. Appends CHANGELOG.md entry with commits since last tag
#   5. Commits with "[skip ci]" to prevent infinite loop
#   6. Creates annotated git tag vX.Y.Z
#   7. Pushes commit + tag to GitLab via HTTPS token
#
# REQUIRED ENV: GITLAB_TOKEN (api + write_repository scopes)
# OPTIONAL ENV: CI_COMMIT_SHORT_SHA, CI_PIPELINE_ID, CI_COMMIT_BRANCH
# =============================================================================
set -euo pipefail

# ─── Read current version ────────────────────────────────────────────────────
# grep exits 1 when mix.exs has no version line; under `set -e` + pipefail a
# bare `CURRENT=$(...)` aborted here without a message, so the error branch
# below was unreachable (GitLab #2109). The failed read and the empty read
# share that branch.
if ! CURRENT=$(grep -m1 'version:' mix.exs | grep -oP '"\K[0-9]+\.[0-9]+\.[0-9]+') \
  || [ -z "$CURRENT" ]; then
  echo "ERROR: Could not read version from mix.exs"
  exit 1
fi

IFS='.' read -r MAJOR MINOR PATCH <<< "$CURRENT"
NEW_VERSION="$MAJOR.$MINOR.$((PATCH + 1))"
NEW_TAG="v$NEW_VERSION"
DATE=$(date +%Y-%m-%d)

echo "Releasing: $CURRENT -> $NEW_VERSION ($NEW_TAG)"

# ─── Bump version in umbrella mix.exs ────────────────────────────────────────
sed -i "s/version: \"$CURRENT\"/version: \"$NEW_VERSION\"/g" mix.exs
# Update release runtime config paths (e.g. /releases/0.3.0/runtime.exs)
sed -i "s|/releases/$CURRENT/|/releases/$NEW_VERSION/|g" mix.exs

# ─── Bump version in all app mix.exs files ───────────────────────────────────
find apps -name "mix.exs" -exec sed -i "s/version: \"$CURRENT\"/version: \"$NEW_VERSION\"/g" {} \;

# ─── Collect git log since last tag ──────────────────────────────────────────
LAST_TAG=$(git describe --tags --abbrev=0 2>/dev/null || echo "")

if [ -n "$LAST_TAG" ]; then
  GIT_LOG=$(git log "${LAST_TAG}..HEAD" \
    --pretty=format:"- %s (%h)" \
    --no-merges \
    | grep -v '\[skip ci\]' \
    | grep -v '\[ci skip\]' \
    | grep -v 'chore(release):' \
    || true)
else
  GIT_LOG=$(git log --pretty=format:"- %s (%h)" --no-merges -30 \
    | grep -v '\[skip ci\]' \
    | grep -v '\[ci skip\]' \
    | grep -v 'chore(release):' \
    || true)
fi

if [ -z "$GIT_LOG" ]; then
  GIT_LOG="- Patch release"
fi

# ─── Update CHANGELOG.md ─────────────────────────────────────────────────────
# Write entry to temp file to avoid heredoc variable-expansion fragility
ENTRY_FILE=$(mktemp)
printf "## [%s] - %s\n\n%s\n\n" "$NEW_VERSION" "$DATE" "$GIT_LOG" > "$ENTRY_FILE"
export CHANGELOG_ENTRY_FILE="$ENTRY_FILE"

python3 - <<'PYEOF'
import re, os

entry_file = os.environ['CHANGELOG_ENTRY_FILE']
with open(entry_file, 'r') as f:
    entry = f.read()

with open('CHANGELOG.md', 'r') as f:
    content = f.read()

if '## [Unreleased]' in content:
    # Insert after [Unreleased] section header
    content = content.replace('## [Unreleased]\n', '## [Unreleased]\n\n' + entry, 1)
else:
    # Insert before first versioned section
    match = re.search(r'^## \[', content, re.MULTILINE)
    if match:
        pos = match.start()
        content = content[:pos] + entry + '\n' + content[pos:]
    else:
        content += '\n' + entry

with open('CHANGELOG.md', 'w') as f:
    f.write(content)

print('CHANGELOG.md updated with', len(entry.splitlines()), 'lines')
PYEOF

rm -f "$ENTRY_FILE"

# ─── Git setup ───────────────────────────────────────────────────────────────
git config user.email "ci-bot@prismatic-platform.local"
git config user.name "Prismatic CI"

# Token-based HTTPS remote (no SSH key needed in CI)
git remote set-url origin \
  "https://ci-token:${GITLAB_TOKEN}@gitlab.com/korczis/prismatic-platform.git"

# ─── Stage changed files ─────────────────────────────────────────────────────
git add mix.exs CHANGELOG.md
# Add app mix.exs files if they exist and were modified
git add apps/*/mix.exs 2>/dev/null || true

# ─── Commit ──────────────────────────────────────────────────────────────────
git commit -m "chore(release): v${NEW_VERSION} [skip ci]

Automated patch release v${NEW_VERSION}

Previous: v${CURRENT}
Triggered by: ${CI_COMMIT_SHORT_SHA:-local}
Pipeline: ${CI_PIPELINE_ID:-manual}
Branch: ${CI_COMMIT_BRANCH:-main}"

# ─── Tag ─────────────────────────────────────────────────────────────────────
if [ -n "$LAST_TAG" ]; then
  TAG_BODY=$(git log "${LAST_TAG}..HEAD" \
    --pretty=format:"- %s" \
    --no-merges \
    | grep -v '\[skip ci\]' \
    | grep -v '\[ci skip\]' \
    | grep -v 'chore(release):' \
    | head -20 \
    || echo "- Patch release")
else
  TAG_BODY=$(git log \
    --pretty=format:"- %s" \
    --no-merges \
    -20 \
    | grep -v '\[skip ci\]' \
    | grep -v '\[ci skip\]' \
    | grep -v 'chore(release):' \
    || echo "- Patch release")
fi

if [ -z "$TAG_BODY" ]; then
  TAG_BODY="- Patch release"
fi

git tag -a "$NEW_TAG" -m "Release $NEW_TAG

$TAG_BODY"

# ─── Push commit + tag ───────────────────────────────────────────────────────
git push origin "HEAD:${CI_COMMIT_BRANCH:-main}"
git push origin "$NEW_TAG"

# ─── Write release info for downstream CI jobs ───────────────────────────────
echo "NEW_VERSION=$NEW_VERSION" > release-info.env
echo "PREVIOUS_VERSION=$CURRENT" >> release-info.env
echo "RELEASE_TAG=$NEW_TAG" >> release-info.env
echo "RELEASE_DATE=$DATE" >> release-info.env

echo ""
echo "Released $NEW_TAG"
echo "  Previous: v$CURRENT"
echo "  New tag:  $NEW_TAG"
echo "  Date:     $DATE"
