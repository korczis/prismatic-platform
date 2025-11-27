#!/usr/bin/env bash
set -Eeuo pipefail

# Configuration
MAX_SIZE_MB=512
TARGET_DIR="${TARGET_DIR:-$(pwd)}"
TIMESTAMP=$(date +%Y%m%d%H%M)
SHALLOW_DEPTH="${SHALLOW_DEPTH:-50}"  # Git history depth (commits)

# Parse arguments
INCLUDE_GIT=true
INCLUDE_ARCHIVES=false
COMPRESSION_LEVEL=9

while [[ $# -gt 0 ]]; do
  case $1 in
    --no-git) INCLUDE_GIT=false; shift ;;
    --include-archives) INCLUDE_ARCHIVES=true; shift ;;
    --shallow-depth) SHALLOW_DEPTH="$2"; shift 2 ;;
    --compression) COMPRESSION_LEVEL="$2"; shift 2 ;;
    -h|--help)
      echo "Usage: $0 [OPTIONS]"
      echo ""
      echo "Options:"
      echo "  --no-git            Exclude .git directory"
      echo "  --include-archives  Include .claude/archives (adds ~400MB)"
      echo "  --shallow-depth N   Git shallow clone depth (default: 50)"
      echo "  --compression N     ZIP compression level 0-9 (default: 9)"
      echo ""
      echo "Target: <${MAX_SIZE_MB}MB for ChatGPT upload"
      exit 0
      ;;
    *) echo "Unknown option: $1"; exit 1 ;;
  esac
done

# Determine output filename
if $INCLUDE_GIT; then
  TARGET="prismatic-platform-src-${TIMESTAMP}.zip"
else
  TARGET="prismatic-platform-src-nogit-${TIMESTAMP}.zip"
fi

echo "📦 Creating $TARGET ..."
echo "   Git history: $($INCLUDE_GIT && echo "yes (depth: $SHALLOW_DEPTH)" || echo "no")"
echo "   Archives: $($INCLUDE_ARCHIVES && echo "yes" || echo "no")"
echo "   Compression: $COMPRESSION_LEVEL"
echo ""

# Create temporary directory for optimized content
TEMP_DIR=$(mktemp -d)
trap "rm -rf $TEMP_DIR" EXIT

# If including git, create shallow clone
if $INCLUDE_GIT; then
  echo "🔄 Creating shallow git clone (depth: $SHALLOW_DEPTH)..."
  git clone --depth "$SHALLOW_DEPTH" --single-branch --branch "$(git branch --show-current)" \
    "file://$(pwd)" "$TEMP_DIR/repo" 2>/dev/null

  # Copy optimized .git
  cp -r "$TEMP_DIR/repo/.git" "$TEMP_DIR/.git-optimized"
  rm -rf "$TEMP_DIR/repo"

  # Aggressive git gc
  pushd "$TEMP_DIR/.git-optimized" > /dev/null
  git gc --aggressive --prune=now 2>/dev/null || true
  popd > /dev/null
fi

# Build exclusion list
EXCLUDES=(
  "*/_build/*"
  "*/deps/*"
  "*/node_modules/*"
  "*.dump"
  "*.log"
  "*/tmp/*"
  "*.DS_Store"
  ".elixir_ls/*"
  "*.beam"
  "*.ez"
  "*.plt"
  "*/.git/*"  # Will add optimized git separately
  ".claude/prismatic-knowledge.duckdb"
  ".claude/backups/*"
)

if ! $INCLUDE_ARCHIVES; then
  EXCLUDES+=(".claude/archives/*")
fi

# Build zip exclude arguments
EXCLUDE_ARGS=""
for pattern in "${EXCLUDES[@]}"; do
  EXCLUDE_ARGS="$EXCLUDE_ARGS -x \"$pattern\""
done

echo "📁 Packing source files..."

# Create zip with sources
eval zip -r -"$COMPRESSION_LEVEL" "$TARGET" \
  CLAUDE.md README.md AGENTS.md \
  mix.exs mix.lock \
  config/ \
  "apps/**/mix.exs" "apps/**/lib" "apps/**/test" "apps/**/priv" \
  scripts/ \
  priv/ \
  rel/ \
  .aiad/ \
  .claude/agents \
  .claude/commands \
  .claude/workflows \
  .claude/protocols \
  .claude/documentation \
  .claude/docs \
  .claude/session-context \
  .claude/reports \
  .github/ \
  .gitlab-ci*.yml \
  docker-compose*.yml \
  Dockerfile* \
  justfile \
  .tool-versions \
  $EXCLUDE_ARGS \
  >/dev/null 2>&1 || true

# Add optimized git if requested
if $INCLUDE_GIT && [ -d "$TEMP_DIR/.git-optimized" ]; then
  echo "📎 Adding optimized git history..."
  pushd "$TEMP_DIR" > /dev/null
  zip -r -"$COMPRESSION_LEVEL" "$TARGET_DIR/$TARGET" .git-optimized -x "*.pack" >/dev/null 2>&1 || true
  popd > /dev/null

  # Rename .git-optimized to .git in archive
  # Note: Will need manual rename after extraction
  echo "   ⚠️  After extraction: mv .git-optimized .git"
fi

# Check final size
FINAL_SIZE=$(stat -f%z "$TARGET" 2>/dev/null || stat -c%s "$TARGET" 2>/dev/null)
FINAL_SIZE_MB=$((FINAL_SIZE / 1024 / 1024))

echo ""
echo "📊 Results:"
echo "   File: $TARGET"
echo "   Size: ${FINAL_SIZE_MB}MB / ${MAX_SIZE_MB}MB limit"

if [ "$FINAL_SIZE_MB" -gt "$MAX_SIZE_MB" ]; then
  echo ""
  echo "⚠️  WARNING: Archive exceeds ${MAX_SIZE_MB}MB limit!"
  echo "   Try: $0 --no-git"
  echo "   Or:  $0 --shallow-depth 20"
  exit 1
fi

echo ""
echo "✅ Packed successfully! Ready for ChatGPT upload."

# Show contents summary
echo ""
echo "📋 Archive contents:"
unzip -l "$TARGET" 2>/dev/null | tail -1
