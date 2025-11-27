#!/usr/bin/env bash
set -Eeuo pipefail

# Configuration
MAX_SIZE_MB=512
TIMESTAMP=$(date +%Y%m%d%H%M)
GIT_DEPTH="${GIT_DEPTH:-100}"  # Last 100 commits

# Parse arguments
INCLUDE_GIT=true
INCLUDE_ARCHIVES=false

while [[ $# -gt 0 ]]; do
  case $1 in
    --no-git) INCLUDE_GIT=false; shift ;;
    --include-archives) INCLUDE_ARCHIVES=true; shift ;;
    --depth) GIT_DEPTH="$2"; shift 2 ;;
    -h|--help)
      echo "Usage: $0 [OPTIONS]"
      echo ""
      echo "Options:"
      echo "  --no-git            Exclude .git directory"
      echo "  --include-archives  Include .claude/archives (adds ~400MB)"
      echo "  --depth N           Git history depth (default: 100 commits)"
      echo ""
      echo "Target: <${MAX_SIZE_MB}MB for ChatGPT upload"
      exit 0
      ;;
    *) echo "Unknown option: $1"; exit 1 ;;
  esac
done

TARGET="prismatic-platform-src-${TIMESTAMP}.zip"
TEMP_DIR=$(mktemp -d)
trap "rm -rf $TEMP_DIR" EXIT

echo "📦 Creating $TARGET ..."
echo "   Git: $($INCLUDE_GIT && echo "yes ($GIT_DEPTH commits)" || echo "no")"
echo "   Archives: $($INCLUDE_ARCHIVES && echo "yes" || echo "no")"

# Create shallow git clone with recent commits
if $INCLUDE_GIT; then
  echo "🔄 Creating shallow clone (last $GIT_DEPTH commits)..."
  git clone --depth "$GIT_DEPTH" --single-branch "file://$(pwd)" "$TEMP_DIR/repo" 2>/dev/null

  # Run gc to minimize size
  pushd "$TEMP_DIR/repo" > /dev/null
  git gc --aggressive --prune=now 2>/dev/null || true
  popd > /dev/null
fi

# Build exclusion list
EXCLUDES=(
  -x "*/_build/*"
  -x "*/deps/*"
  -x "*/node_modules/*"
  -x "*.dump"
  -x "*.log"
  -x "*/tmp/*"
  -x "*.DS_Store"
  -x ".elixir_ls/*"
  -x "*.beam"
  -x "*.ez"
  -x "*.plt"
  -x ".claude/prismatic-knowledge.duckdb"
  -x ".claude/backups/*"
)

if ! $INCLUDE_GIT; then
  EXCLUDES+=(-x ".git/*")
fi

if ! $INCLUDE_ARCHIVES; then
  EXCLUDES+=(-x ".claude/archives/*")
fi

echo "📁 Packing source files..."

# Pack sources
zip -r -9 "$TARGET" \
  CLAUDE.md README.md AGENTS.md \
  mix.exs mix.lock config/ \
  apps/*/mix.exs apps/*/lib apps/*/test apps/*/priv \
  scripts/ priv/ rel/ \
  .aiad/ \
  .claude/agents .claude/commands .claude/workflows \
  .claude/protocols .claude/documentation .claude/docs \
  .claude/session-context .claude/reports \
  .github/ .gitlab-ci*.yml \
  docker-compose*.yml Dockerfile* \
  justfile .tool-versions \
  "${EXCLUDES[@]}" \
  2>/dev/null || true

# Add optimized git
if $INCLUDE_GIT && [ -d "$TEMP_DIR/repo/.git" ]; then
  echo "📎 Adding git history ($GIT_DEPTH commits)..."
  pushd "$TEMP_DIR/repo" > /dev/null
  zip -r -9 "$OLDPWD/$TARGET" .git 2>/dev/null || true
  popd > /dev/null
fi

# Check final size
FINAL_SIZE=$(stat -f%z "$TARGET" 2>/dev/null || stat -c%s "$TARGET" 2>/dev/null)
FINAL_SIZE_MB=$((FINAL_SIZE / 1024 / 1024))

echo ""
echo "📊 Size: ${FINAL_SIZE_MB}MB / ${MAX_SIZE_MB}MB"

if [ "$FINAL_SIZE_MB" -gt "$MAX_SIZE_MB" ]; then
  echo "⚠️  Too large! Try: $0 --no-git or --depth 50"
  exit 1
fi

echo "✅ Done: $TARGET (with $GIT_DEPTH commits history)"
