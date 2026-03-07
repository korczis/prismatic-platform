#!/bin/bash
set -euo pipefail

# Platform State Snapshot Script
# Creates a timestamped snapshot of platform statistics
# Usage: ./scripts/platform-snapshot.sh [description]

set -euo pipefail

TIMESTAMP=$(date '+%Y-%m-%d-%H%M%S')
DESCRIPTION="${1:-regular-snapshot}"
SNAPSHOT_FILE=".claude/platform-snapshots/${TIMESTAMP}-${DESCRIPTION}.json"

# Create snapshots directory if it doesn't exist
mkdir -p .claude/platform-snapshots

echo "📸 Creating platform snapshot: ${SNAPSHOT_FILE}"

# Gather statistics
TOTAL_FILES=$(find . -type f | wc -l | tr -d ' ')
ELIXIR_FILES=$(find . -name "*.ex" -o -name "*.exs" | wc -l | tr -d ' ')
MARKDOWN_FILES=$(find . -name "*.md" | wc -l | tr -d ' ')
TEST_FILES=$(find . -name "*_test.exs" -o -name "*_test.ex" | wc -l | tr -d ' ')
APP_COUNT=$(ls apps/ | wc -l | tr -d ' ')
AGENT_COUNT=$(find . -name "*.agent.md" -type f | wc -l | tr -d ' ')
COMMAND_COUNT=$(find . -name "*.cmd.md" -type f | wc -l | tr -d ' ')

# Get git info
GIT_COMMIT=$(git rev-parse HEAD)
GIT_BRANCH=$(git branch --show-current)
GIT_STATUS=$(git status --porcelain | wc -l | tr -d ' ')

# Create JSON snapshot
cat > "$SNAPSHOT_FILE" <<EOF
{
  "timestamp": "$(date -u +%Y-%m-%dT%H:%M:%SZ)",
  "description": "$DESCRIPTION",
  "git": {
    "commit": "$GIT_COMMIT",
    "branch": "$GIT_BRANCH",
    "unstaged_changes": $GIT_STATUS
  },
  "statistics": {
    "total_files": $TOTAL_FILES,
    "elixir_files": $ELIXIR_FILES,
    "markdown_files": $MARKDOWN_FILES,
    "test_files": $TEST_FILES,
    "apps": $APP_COUNT,
    "agents": $AGENT_COUNT,
    "commands": $COMMAND_COUNT
  },
  "platform_version": "$(grep '^**Version**:' CLAUDE.md | sed 's/\*\*Version\*\*: *//' || echo 'unknown')",
  "quality_dna": $(cat .claude/quality-dna/current-state.json 2>/dev/null || echo '{}')
}
EOF

echo "✅ Snapshot created: $SNAPSHOT_FILE"

# Show summary
echo ""
echo "📊 SNAPSHOT SUMMARY"
echo "==================="
echo "Timestamp: $(date)"
echo "Commit: ${GIT_COMMIT:0:8}"
echo "Branch: $GIT_BRANCH"
echo "Files: $TOTAL_FILES total, $ELIXIR_FILES Elixir, $TEST_FILES tests"
echo "Apps: $APP_COUNT"
echo "Agents: $AGENT_COUNT"
echo "Commands: $COMMAND_COUNT"

# Cleanup old snapshots (keep last 50)
echo ""
echo "🧹 Cleaning up old snapshots..."
find .claude/platform-snapshots -name "*.json" -type f | sort | head -n -50 | xargs rm -f 2>/dev/null || true
REMAINING=$(find .claude/platform-snapshots -name "*.json" -type f | wc -l | tr -d ' ')
echo "Snapshots remaining: $REMAINING"