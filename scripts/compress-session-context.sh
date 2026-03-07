#!/usr/bin/env bash
set -euo pipefail
#
# Session Context Compression Script
# Compresses old session context files while preserving searchability and restoration capability
#
# Usage:
#   ./scripts/compress-session-context.sh [--dry-run] [--days-old N]
#
# Options:
#   --dry-run      Show what would be compressed without making changes
#   --days-old N   Compress sessions older than N days (default: 7)
#   --help         Show this help message
#

set -Eeuo pipefail

# Configuration
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd "${SCRIPT_DIR}/.." && pwd)"
SESSION_DIR="${PROJECT_ROOT}/.claude/session-context"
ARCHIVE_DIR="${PROJECT_ROOT}/.claude/session-context-archive"
COMPRESSED_DIR="${SESSION_DIR}/compressed"
DAYS_OLD=7
DRY_RUN=false

# Colors
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# Parse arguments
while [[ $# -gt 0 ]]; do
  case $1 in
    --dry-run)
      DRY_RUN=true
      shift
      ;;
    --days-old)
      DAYS_OLD="$2"
      shift 2
      ;;
    --help)
      head -n 15 "$0" | tail -n 10
      exit 0
      ;;
    *)
      echo -e "${RED}Unknown option: $1${NC}"
      exit 1
      ;;
  esac
done

# Helper functions
log_info() {
  echo -e "${BLUE}ℹ${NC} $*"
}

log_success() {
  echo -e "${GREEN}✓${NC} $*"
}

log_warning() {
  echo -e "${YELLOW}⚠${NC} $*"
}

log_error() {
  echo -e "${RED}✗${NC} $*"
}

# Create directories
if [[ "$DRY_RUN" == "false" ]]; then
  mkdir -p "$ARCHIVE_DIR"
  mkdir -p "$COMPRESSED_DIR"
fi

# Find session files older than N days (excluding LATEST_SESSION.md and compressed/)
log_info "Scanning for session files older than ${DAYS_OLD} days..."

# Use find to get files older than N days
OLD_SESSION_FILES=$(find "$SESSION_DIR" -maxdepth 1 -type f -name "2025-*.md" -mtime +${DAYS_OLD} 2>/dev/null || true)

if [[ -z "$OLD_SESSION_FILES" ]]; then
  log_info "No session files found older than ${DAYS_OLD} days"
  exit 0
fi

# Count files
FILE_COUNT=$(echo "$OLD_SESSION_FILES" | wc -l | tr -d ' ')
log_info "Found ${FILE_COUNT} session files to compress"

# Calculate total size
TOTAL_SIZE=$(echo "$OLD_SESSION_FILES" | xargs wc -c 2>/dev/null | tail -1 | awk '{print $1}')
TOTAL_SIZE_MB=$(echo "scale=2; $TOTAL_SIZE / 1024 / 1024" | bc)
log_info "Total size: ${TOTAL_SIZE_MB} MB"

if [[ "$DRY_RUN" == "true" ]]; then
  log_warning "DRY RUN MODE - No changes will be made"
  echo ""
  echo "Files to be compressed:"
  echo "$OLD_SESSION_FILES"
  exit 0
fi

# Process each session file
COMPRESSED_COUNT=0
TOTAL_COMPRESSED_SIZE=0

while IFS= read -r session_file; do
  if [[ -z "$session_file" ]] || [[ ! -f "$session_file" ]]; then
    continue
  fi

  filename=$(basename "$session_file")

  # Skip if already processed
  if [[ -f "${COMPRESSED_DIR}/${filename}" ]]; then
    log_warning "Skipping ${filename} (already compressed)"
    continue
  fi

  log_info "Compressing: ${filename}"

  # Extract key information using awk/sed
  {
    echo "# ${filename}"
    echo ""
    echo "**Status**: COMPRESSED (Original archived to \`.claude/session-context-archive/${filename}\`)"
    echo ""

    # Extract title/mission
    grep -E "^#+ |^\*\*Mission\*\*:|^\*\*Objective\*\*:|^\*\*Status\*\*:" "$session_file" | head -20 || true
    echo ""

    # Extract key achievements
    echo "## Key Achievements"
    grep -A 5 -E "^## (Key |Achievements|Deliverables|Summary)" "$session_file" | head -30 || echo "- See archived version for details"
    echo ""

    # Extract deliverables
    echo "## Deliverables"
    grep -A 10 -E "^## Deliverables|^\*\*Deliverables\*\*" "$session_file" | head -20 || echo "- See archived version for details"
    echo ""

    # Extract files modified
    echo "## Files Modified"
    grep -E "^- \`.*\.(ex|exs|md|sh|yml|toml)\`|^  - |^    -" "$session_file" | head -30 || echo "- See archived version for details"
    echo ""

    # Restoration instructions
    echo "---"
    echo ""
    echo "## Restoration"
    echo ""
    echo "**Full session content archived to**: \`.claude/session-context-archive/${filename}\`"
    echo ""
    echo "To restore full context:"
    echo "\`\`\`bash"
    echo "cp .claude/session-context-archive/${filename} .claude/session-context/${filename}"
    echo "\`\`\`"
    echo ""
    echo "**Compression Date**: $(date +'%Y-%m-%d %H:%M:%S')"
    echo "**Original Size**: $(wc -c < "$session_file" | awk '{printf "%.2f KB", $1/1024}')"
  } > "${COMPRESSED_DIR}/${filename}"

  # Move original to archive
  cp "$session_file" "${ARCHIVE_DIR}/${filename}"

  # Replace original with compressed version
  mv "${COMPRESSED_DIR}/${filename}" "$session_file"

  # Calculate compression ratio
  ORIGINAL_SIZE=$(wc -c < "${ARCHIVE_DIR}/${filename}")
  COMPRESSED_SIZE=$(wc -c < "$session_file")
  RATIO=$(echo "scale=1; (1 - $COMPRESSED_SIZE / $ORIGINAL_SIZE) * 100" | bc)

  COMPRESSED_COUNT=$((COMPRESSED_COUNT + 1))
  TOTAL_COMPRESSED_SIZE=$((TOTAL_COMPRESSED_SIZE + ORIGINAL_SIZE - COMPRESSED_SIZE))

  log_success "Compressed ${filename} (${RATIO}% reduction)"
done <<< "$OLD_SESSION_FILES"

echo ""
log_success "Compression complete!"
echo ""
echo "Statistics:"
echo "  Files compressed: ${COMPRESSED_COUNT}"
echo "  Space saved: $(echo "scale=2; $TOTAL_COMPRESSED_SIZE / 1024 / 1024" | bc) MB"
echo "  Archive location: ${ARCHIVE_DIR}"
echo ""
log_info "All original files preserved in: ${ARCHIVE_DIR}"
log_info "Compressed summaries in: ${SESSION_DIR}"
