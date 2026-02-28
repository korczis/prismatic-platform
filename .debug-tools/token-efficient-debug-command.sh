#!/bin/bash

# Token-Efficient Debug Command
# Usage: ./token-efficient-debug.sh <issue-type> <target>

ISSUE_TYPE="$1"
TARGET="$2"
TIMESTAMP=$(date +%Y-%m-%d-%H%M%S)
DEBUG_DIR=".debug-reports/$TIMESTAMP"

mkdir -p "$DEBUG_DIR"

echo "🔍 Token-Efficient Debug Started"
echo "Issue: $ISSUE_TYPE | Target: $TARGET"
echo "Output: $DEBUG_DIR/"

# Route to appropriate diagnostic script
case "$ISSUE_TYPE" in
    "vet-modal"|"modal")
        echo "Running VET modal diagnostics..."
        .debug-tools/vet-modal-debug.sh "$TARGET" > "$DEBUG_DIR/diagnostic-report.md"
        ;;
    "api-timeout"|"timeout")
        echo "Running API timeout diagnostics..."
        # TODO: Create api-timeout-debug.sh
        echo "API timeout diagnostics not implemented yet" > "$DEBUG_DIR/diagnostic-report.md"
        ;;
    "compilation"|"compile")
        echo "Running compilation diagnostics..."
        mix compile 2>&1 > "$DEBUG_DIR/compilation-report.md"
        ;;
    *)
        echo "Unknown issue type: $ISSUE_TYPE"
        echo "Available types: vet-modal, api-timeout, compilation"
        exit 1
        ;;
esac

# Generate LLM prompt with minimal context
cat > "$DEBUG_DIR/llm-prompt.md" << EOF
# DEBUG ANALYSIS REQUEST

## Issue Summary
Type: $ISSUE_TYPE
Target: $TARGET
Generated: $(date)

## Diagnostic Report
\`\`\`
$(cat "$DEBUG_DIR/diagnostic-report.md")
\`\`\`

## Request
Based on the diagnostic report above, provide:
1. Root cause analysis
2. Specific fix recommendations
3. Prevention strategy

Keep response concise and actionable.
EOF

echo ""
echo "✅ Debug data collected efficiently"
echo "📄 Diagnostic report: $DEBUG_DIR/diagnostic-report.md"
echo "🤖 LLM prompt ready: $DEBUG_DIR/llm-prompt.md"
echo ""
echo "Next step: Use LLM prompt for efficient analysis"