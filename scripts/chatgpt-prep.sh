#!/bin/bash
set -euo pipefail
# ChatGPT Preparation Script
# Packs sources and prepares context for ChatGPT consultation

set -Eeuo pipefail

OUTPUT_DIR="${PACK_SOURCES_OUTPUT_DIR:-/tmp/chatgpt-prep}"
mkdir -p "$OUTPUT_DIR"

echo "╔═══════════════════════════════════════════════════════════════╗"
echo "║           ChatGPT Preparation Script                         ║"
echo "╚═══════════════════════════════════════════════════════════════╝"

# Get timestamp
TIMESTAMP=$(date +%Y%m%d-%H%M)

# Pack sources using CI script (more reliable)
echo ""
echo "📦 Packing sources..."
PACK_SOURCES_OUTPUT_DIR="$OUTPUT_DIR" ./scripts/ci/pack-sources-ci.sh 2>&1 | tail -10

# Find the generated zip
ZIP_FILE=$(ls -t "$OUTPUT_DIR"/*.zip 2>/dev/null | head -1)

if [ -f "$ZIP_FILE" ]; then
    SIZE=$(du -h "$ZIP_FILE" | cut -f1)
    echo ""
    echo "✅ Pack complete!"
    echo "   File: $ZIP_FILE"
    echo "   Size: $SIZE"

    # Create context summary
    CONTEXT_FILE="$OUTPUT_DIR/chatgpt-context-$TIMESTAMP.md"
    cat > "$CONTEXT_FILE" << 'CONTEXT'
# Prismatic Platform Context for ChatGPT

## Platform Overview
- **Quality Score**: 100/100 (LEGENDARY)
- **Generation**: 12 (Epistemic Robustness)
- **Agents**: 370 (100% coverage)
- **Commands**: 186

## Key Technologies
- Elixir 1.19+ / Phoenix / LiveView
- PostgreSQL / ETS / Meilisearch / KuzuDB
- TailwindCSS / Flowbite

## Key Directories
- `apps/` - 62 umbrella applications
- `.aiad/` - AI-Assisted Development ecosystem
- `.claude/` - Session context and reports
- `docs/` - Architecture documentation

## Quality Enforcement
- NO MERCY, NO DOUBTS doctrine
- 13 quality gates (all perfect)
- Mycelial pattern propagation
- Genetic algorithm evolution

## Current Focus
- HAWKEYE: Visitor Intelligence
- Generation 12: Epistemic Robustness
- 100% spec compliance achieved

CONTEXT

    echo ""
    echo "📋 Context file: $CONTEXT_FILE"
    echo ""
    echo "╔═══════════════════════════════════════════════════════════════╗"
    echo "║  Ready for ChatGPT consultation!                             ║"
    echo "║  Upload: $ZIP_FILE                                           ║"
    echo "╚═══════════════════════════════════════════════════════════════╝"
else
    echo "❌ Pack failed - no zip file found"
    exit 1
fi
