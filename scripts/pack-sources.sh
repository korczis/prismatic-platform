#!/usr/bin/env bash
set -Eeuo pipefail
TARGET="prismatic-platform-src-$(date +%Y%m%d%H%M).zip"

echo "Creating $TARGET ..."

zip -r "$TARGET" \
  .git AGENTS.md README.md CLAUDE.md *.md mix.exs config/ apps/**/mix.exs apps/**/lib apps/**/test \
  scripts/ priv/ rel/ .aiad/ .claude/ *.md \
  -x "*/_build/*" "*/deps/*" "*/node_modules/*" "*.dump" "*.log" \
     "*/tmp/*" "*.DS_Store" ".elixir_ls/*" \
  >/dev/null

echo "✅ Packed $TARGET (only source, no compiled junk)"
