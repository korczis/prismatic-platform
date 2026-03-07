#!/bin/bash
set -euo pipefail
set -Eeuo pipefail

# Quick fix for camelCase module names in test files

echo "Fixing camelCase module names to PascalCase..."

# Create backup first
cp -r apps/prismatic_web/test/prismatic_web/live apps/prismatic_web/test/prismatic_web/live.backup

# Fix common patterns
find apps/prismatic_web/test/prismatic_web/live -name "*.exs" -exec sed -i '' \
    -e 's/endToEndStreamingLiveTest/EndToEndStreamingLiveTest/g' \
    -e 's/inspectorLiveTest/InspectorLiveTest/g' \
    -e 's/transcriptLiveTest/TranscriptLiveTest/g' \
    -e 's/runOrchestratorLiveTest/RunOrchestratorLiveTest/g' \
    -e 's/validationSessionsLiveTest/ValidationSessionsLiveTest/g' \
    -e 's/validationSessionLiveTest/ValidationSessionLiveTest/g' \
    -e 's/validationOrchestratorLiveTest/ValidationOrchestratorLiveTest/g' \
    -e 's/pricingLiveTest/PricingLiveTest/g' \
    -e 's/analyticsLiveTest/AnalyticsLiveTest/g' \
    {} \;

# More comprehensive pattern replacement
find apps/prismatic_web/test/prismatic_web/live -name "*.exs" -exec sed -i '' \
    -e 's/\([a-z]\)\([A-Z][a-z]*LiveTest\)/\U\1\E\2/g' \
    {} \;

echo "✅ Module name fixes applied!"

# Test compilation
echo "🧪 Testing compilation..."
if mix test --no-start apps/prismatic_web/test/prismatic_web/live --dry-run > /dev/null 2>&1; then
    echo "✅ All files compile successfully!"
    rm -rf apps/prismatic_web/test/prismatic_web/live.backup
    echo "🗑️  Backup removed (fixes successful)"
else
    echo "⚠️  Compilation issues detected, checking errors..."
    mix test --no-start apps/prismatic_web/test/prismatic_web/live --dry-run 2>&1 | grep -E "(warning|error)" | head -10
fi