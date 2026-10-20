#!/usr/bin/env bash
set -euo pipefail
# ═══════════════════════════════════════════════════════════════════════════════
# ChatGPT PROJECT STATUS Pack - Auto-generate status + pack for upload
# ═══════════════════════════════════════════════════════════════════════════════
#
# Generates a concise PROJECT_STATUS.md with platform health, recent changes,
# and key metrics, then packs it with source into a ChatGPT-optimized archive.
#
# Usage:
#   ./scripts/chatgpt-status-pack.sh              # Generate + pack + open
#   ./scripts/chatgpt-status-pack.sh --no-open    # Generate + pack only
#   ./scripts/chatgpt-status-pack.sh --status-only # Generate status MD only
#
# ═══════════════════════════════════════════════════════════════════════════════

export COPYFILE_DISABLE=1

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"
cd "$PROJECT_ROOT"

TIMESTAMP=$(date +%Y%m%d-%H%M%S)
DATE_HUMAN=$(date +"%Y-%m-%d %H:%M")
OUTPUT_DIR=".pack"
STATUS_ONLY=false
NO_OPEN=false

# Parse args
for arg in "$@"; do
  case "$arg" in
    --status-only) STATUS_ONLY=true ;;
    --no-open) NO_OPEN=true ;;
    --help|-h)
      echo "Usage: $0 [--status-only] [--no-open] [--help]"
      exit 0 ;;
  esac
done

mkdir -p "$OUTPUT_DIR"

# ─────────────────────────────────────────────────────────────────────────────
# PHASE 1: Collect platform data
# ─────────────────────────────────────────────────────────────────────────────

echo "Collecting platform status..."

# Git info
GIT_BRANCH=$(git rev-parse --abbrev-ref HEAD 2>/dev/null || echo "unknown")
GIT_COMMIT=$(git rev-parse --short HEAD 2>/dev/null || echo "unknown")
GIT_COMMIT_FULL=$(git rev-parse HEAD 2>/dev/null || echo "unknown")
GIT_COMMIT_TIME=$(git log -1 --format=%cI HEAD 2>/dev/null || echo "unknown")
GIT_COMMIT_MSG=$(git log -1 --format=%s HEAD 2>/dev/null || echo "unknown")

# Counts
APP_COUNT=$(ls -d apps/*/ 2>/dev/null | wc -l | tr -d ' ')
SOURCE_FILES=$(git ls-tree -r --name-only HEAD 2>/dev/null | grep -c '\.ex$' || echo 0)
TEST_FILES=$(git ls-tree -r --name-only HEAD 2>/dev/null | grep -c '_test\.exs$' || echo 0)
SCRIPT_COUNT=$(git ls-tree -r --name-only HEAD 2>/dev/null | grep -c '\.sh$' || echo 0)

# Recent commits (last 20)
RECENT_COMMITS=$(git log --oneline -20 2>/dev/null || echo "N/A")

# Recent changes summary (last 5 commits)
CHANGED_SUMMARY=$(git diff --stat HEAD~5 HEAD 2>/dev/null | tail -1 || echo "N/A")

# Files changed in last 24h
RECENT_24H=$(git log --since="24 hours ago" --oneline 2>/dev/null | wc -l | tr -d ' ')

# Files changed in last 7 days
RECENT_7D=$(git log --since="7 days ago" --oneline 2>/dev/null | wc -l | tr -d ' ')

# Health score (if available)
HEALTH_SCORE=$(mix health.score 2>/dev/null | grep -oE '[0-9]+\.[0-9]+' | head -1 || echo "N/A")

# Compilation status (single compile, capture output once).
# The exit status is kept: `$(mix compile || true)` discarded it, so a compile
# error without a "warning:" line was reported as CLEAN. `grep -c` prints 0
# itself when nothing matches; `|| echo 0` appended a second 0.
COMPILE_STATUS="unknown"
COMPILE_EXIT=0
COMPILE_OUTPUT=$(mix compile 2>&1) || COMPILE_EXIT=$?
COMPILE_WARNINGS=$(printf '%s\n' "$COMPILE_OUTPUT" | grep -c "warning:" || true)
if [[ "$COMPILE_EXIT" -ne 0 ]]; then
  COMPILE_STATUS="FAILED (exit $COMPILE_EXIT)"
elif [[ "$COMPILE_WARNINGS" -gt 0 ]]; then
  COMPILE_STATUS="$COMPILE_WARNINGS warnings"
else
  COMPILE_STATUS="CLEAN"
fi

# Open GitLab issues (if available)
OPEN_ISSUES="N/A"
if [[ -n "${GITLAB_TOKEN:-}" ]] && [[ -n "${GITLAB_PROJECT_ID:-}" ]]; then
  OPEN_ISSUES=$(curl -s --header "PRIVATE-TOKEN: $GITLAB_TOKEN" \
    "https://gitlab.com/api/v4/projects/$(echo "$GITLAB_PROJECT_ID" | sed 's/\//%2F/g')/issues?state=opened&per_page=100" 2>/dev/null | \
    python3 -c "import sys,json; data=json.load(sys.stdin); print(len(data))" 2>/dev/null || echo "N/A")
fi

# Top 10 largest apps by file count
TOP_APPS=$(git ls-tree -r --name-only HEAD 2>/dev/null | grep '^apps/' | cut -d/ -f2 | \
  sort | uniq -c | sort -rn | awk 'NR<=10 {printf "| %s | %d |\n", $2, $1}')

# ─────────────────────────────────────────────────────────────────────────────
# PHASE 2: Generate PROJECT_STATUS.md
# ─────────────────────────────────────────────────────────────────────────────

STATUS_FILE="$OUTPUT_DIR/PROJECT_STATUS.md"

cat > "$STATUS_FILE" << EOF
# PROJECT STATUS - Prismatic Platform

**Generated**: $DATE_HUMAN
**Branch**: $GIT_BRANCH
**Commit**: $GIT_COMMIT ($GIT_COMMIT_TIME)
**Last commit**: $GIT_COMMIT_MSG

---

## Platform Metrics

| Metric | Value |
|--------|-------|
| Umbrella Apps | $APP_COUNT |
| Source Files (.ex) | $SOURCE_FILES |
| Test Files (_test.exs) | $TEST_FILES |
| Shell Scripts (.sh) | $SCRIPT_COUNT |
| Health Score | $HEALTH_SCORE |
| Compilation | $COMPILE_STATUS |
| Open GitLab Issues | $OPEN_ISSUES |

## Activity

| Period | Commits |
|--------|---------|
| Last 24 hours | $RECENT_24H |
| Last 7 days | $RECENT_7D |

**Last 5 commits change summary**: $CHANGED_SUMMARY

## Top 10 Apps (by file count)

| App | Files |
|-----|-------|
$TOP_APPS

## Recent Commits (last 20)

\`\`\`
$RECENT_COMMITS
\`\`\`

## Key Files to Review

When analyzing this archive, start with:
1. \`CLAUDE.md\` - Platform navigation hub and doctrine
2. \`AGENTS.md\` - Agent ecosystem overview
3. \`mix.exs\` - Umbrella structure and dependencies
4. \`config/\` - Runtime configuration
5. \`apps/prismatic/\` - Core platform logic
6. \`apps/prismatic_web/\` - Web interface (Phoenix LiveView)

## What to Ask Me

Good questions for this project status:
- "What changed in the last week?"
- "Summarize the architecture"
- "What are the biggest apps and what do they do?"
- "Find potential issues in [app name]"
- "What tests exist for [module]?"
- "Explain the AIAD agent system"
- "Review the deployment configuration"

---

*Auto-generated by chatgpt-status-pack.sh*
EOF

echo "Generated: $STATUS_FILE"

if $STATUS_ONLY; then
  cat "$STATUS_FILE"
  exit 0
fi

# ─────────────────────────────────────────────────────────────────────────────
# PHASE 3: Pack archive with status
# ─────────────────────────────────────────────────────────────────────────────

echo "Packing archive for ChatGPT upload..."

ARCHIVE_NAME="prismatic-status-${TIMESTAMP}.zip"
ARCHIVE_PATH="$OUTPUT_DIR/$ARCHIVE_NAME"

# Use canonical pack-sources.sh with chatgpt profile, output to .pack/.
# --allow-dirty because the status pack is invoked from developer workflow on
# a typically-dirty tree; the manifest will record dirty=true accordingly.
bash "$SCRIPT_DIR/pack-sources.sh" --profile chatgpt --allow-dirty --output-dir "$OUTPUT_DIR" --quiet 2>/dev/null || true

# Find the generated archive
# ls exits non-zero when pack-sources.sh produced no zip; under `set -e` +
# pipefail a bare assignment aborted the script here, so the minimal-archive
# fallback below was unreachable (GitLab #2109).
PACK_ARCHIVE=$(ls -t "$OUTPUT_DIR"/prismatic-platform-chatgpt-*.zip 2>/dev/null | awk 'NR<=1') \
  || PACK_ARCHIVE=""

if [[ -z "$PACK_ARCHIVE" ]]; then
  echo "Warning: pack-sources.sh didn't produce a zip, creating minimal archive..."
  # Fallback: create minimal zip with status + key files
  zip -q "$ARCHIVE_PATH" \
    "$STATUS_FILE" \
    CLAUDE.md \
    AGENTS.md \
    README.md \
    mix.exs \
    2>/dev/null || true
  PACK_ARCHIVE="$ARCHIVE_PATH"
fi

# Add PROJECT_STATUS.md into the existing archive
zip -qj "$PACK_ARCHIVE" "$STATUS_FILE" 2>/dev/null || true

# Both zip calls tolerate failure, so the archive may not exist (zip missing,
# OUTPUT_DIR not writable). Do not report a pack that was never written.
if [[ ! -f "$PACK_ARCHIVE" ]]; then
  echo "Error: no archive was written at $PACK_ARCHIVE" >&2
  exit 1
fi

ARCHIVE_SIZE=$(stat -f%z "$PACK_ARCHIVE" 2>/dev/null || stat -c%s "$PACK_ARCHIVE" 2>/dev/null || echo 0)
ARCHIVE_SIZE_MB=$((ARCHIVE_SIZE / 1024 / 1024))

# ─────────────────────────────────────────────────────────────────────────────
# PHASE 4: Generate upload instructions
# ─────────────────────────────────────────────────────────────────────────────

INSTRUCTIONS_FILE="$OUTPUT_DIR/UPLOAD_NOW.md"
cat > "$INSTRUCTIONS_FILE" << EOF
# Upload to ChatGPT - PROJECT STATUS

## Quick Steps

1. Open: https://chatgpt.com
2. Go to your **PROJECT STATUS** project
3. Click **"Project files"** (or the + button)
4. Drag and drop: \`$(basename "$PACK_ARCHIVE")\`
5. Ask: "Read PROJECT_STATUS.md and give me the update"

## Archive Details

- **File**: $(basename "$PACK_ARCHIVE")
- **Size**: ${ARCHIVE_SIZE_MB}MB
- **Location**: $PACK_ARCHIVE
- **Generated**: $DATE_HUMAN
- **Commit**: $GIT_COMMIT

## Suggested First Prompt

> I've uploaded the latest Prismatic Platform archive. Please read
> PROJECT_STATUS.md first, then summarize:
> 1. Current platform health and metrics
> 2. What changed recently (last 20 commits)
> 3. Any concerns or suggestions

EOF

# ─────────────────────────────────────────────────────────────────────────────
# PHASE 5: Open for upload
# ─────────────────────────────────────────────────────────────────────────────

echo ""
echo "=========================================="
echo "  ChatGPT PROJECT STATUS Pack Complete"
echo "=========================================="
echo ""
echo "  Archive: $(basename "$PACK_ARCHIVE")"
echo "  Size:    ${ARCHIVE_SIZE_MB}MB"
echo "  Status:  $STATUS_FILE"
echo ""
echo "  Upload to: ChatGPT > PROJECT STATUS > Project files"
echo ""

if ! $NO_OPEN; then
  # Copy archive path to clipboard (macOS)
  if command -v pbcopy &>/dev/null; then
    echo "$PACK_ARCHIVE" | tr -d '\n' | pbcopy
    echo "  Archive path copied to clipboard!"
  fi

  # Open the output directory in Finder (macOS)
  if command -v open &>/dev/null; then
    open "$OUTPUT_DIR"
    echo "  Opened $OUTPUT_DIR in Finder - drag the zip to ChatGPT"
  fi

  # Open ChatGPT in browser
  if command -v open &>/dev/null; then
    open "https://chatgpt.com"
    echo "  Opened ChatGPT in browser"
  fi
fi

echo ""
echo "Done."
