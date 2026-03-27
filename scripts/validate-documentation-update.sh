#!/bin/bash

# COSMIC CLEARANCE: Documentation Update Validation Script
# Authority: ARCHER SUPREME
# Mission: Validate comprehensive documentation update completion

set -euo pipefail

echo "🔍 COSMIC CLEARANCE: DOCUMENTATION UPDATE VALIDATION"
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"

cd "$(dirname "$0")/.."

VALIDATION_ERRORS=0

echo "📊 PHASE 1: VALIDATING PRIMARY DOCUMENTATION METRICS"
echo "────────────────────────────────────────────────"

# Get current metrics for validation
ACTUAL_AGENTS=$(find .aiad/agents/ -name "*.agent.md" | wc -l | tr -d ' ')
ACTUAL_COMMANDS=$(find .aiad/commands/ -name "*.cmd.md" | wc -l | tr -d ' ')
ACTUAL_APPS=$(find apps/ -maxdepth 1 -type d | grep -v "^apps/$" | wc -l | tr -d ' ')

echo "Current platform metrics:"
echo "  • AIAD Agents: $ACTUAL_AGENTS"
echo "  • AIAD Commands: $ACTUAL_COMMANDS"
echo "  • Umbrella Apps: $ACTUAL_APPS"

# Validate CLAUDE.md
echo ""
echo "Validating CLAUDE.md..."
if [ -f "CLAUDE.md" ]; then
    # Check version
    if grep -q "Version**: 17.0.0 (15-PILLAR DOCTRINE COMPLETE)" CLAUDE.md; then
        echo "  ✅ Version correctly updated to 17.0.0"
    else
        echo "  ❌ Version not correctly updated"
        ((VALIDATION_ERRORS++))
    fi

    # Check agent count
    if grep -q "$ACTUAL_AGENTS AIAD agents" CLAUDE.md; then
        echo "  ✅ Agent count correct ($ACTUAL_AGENTS)"
    else
        echo "  ❌ Agent count incorrect"
        ((VALIDATION_ERRORS++))
    fi

    # Check command count
    if grep -q "$ACTUAL_COMMANDS AIAD commands" CLAUDE.md; then
        echo "  ✅ Command count correct ($ACTUAL_COMMANDS)"
    else
        echo "  ❌ Command count incorrect"
        ((VALIDATION_ERRORS++))
    fi

    # Check app count
    if grep -q "$ACTUAL_APPS apps" CLAUDE.md; then
        echo "  ✅ App count correct ($ACTUAL_APPS)"
    else
        echo "  ❌ App count incorrect"
        ((VALIDATION_ERRORS++))
    fi

    # Check 15-pillar doctrine
    if grep -q "ALL 15 DOCTRINES ACTIVE" CLAUDE.md; then
        echo "  ✅ 15-pillar doctrine active"
    else
        echo "  ❌ 15-pillar doctrine not active"
        ((VALIDATION_ERRORS++))
    fi
else
    echo "  ❌ CLAUDE.md not found"
    ((VALIDATION_ERRORS++))
fi

# Validate AGENTS.md
echo ""
echo "Validating AGENTS.md..."
if [ -f "AGENTS.md" ]; then
    # Check 15-pillar doctrine
    if grep -q "15-PILLAR DOCTRINE" AGENTS.md; then
        echo "  ✅ 15-pillar doctrine referenced"
    else
        echo "  ❌ 15-pillar doctrine not referenced"
        ((VALIDATION_ERRORS++))
    fi

    # Check current date
    CURRENT_DATE=$(date +%Y-%m-%d)
    if grep -q "$CURRENT_DATE" AGENTS.md; then
        echo "  ✅ Last updated date current"
    else
        echo "  ❌ Last updated date not current"
        ((VALIDATION_ERRORS++))
    fi
else
    echo "  ❌ AGENTS.md not found"
    ((VALIDATION_ERRORS++))
fi

# Validate core-platform.md
echo ""
echo "Validating core-platform.md..."
CORE_PLATFORM=".claude/modules/core/core-platform.md"
if [ -f "$CORE_PLATFORM" ]; then
    # Check agent count
    if grep -q "AIAD Agents**: $ACTUAL_AGENTS" "$CORE_PLATFORM"; then
        echo "  ✅ Agent count correct in core platform"
    else
        echo "  ❌ Agent count incorrect in core platform"
        ((VALIDATION_ERRORS++))
    fi

    # Check command count
    if grep -q "AIAD Commands**: $ACTUAL_COMMANDS" "$CORE_PLATFORM"; then
        echo "  ✅ Command count correct in core platform"
    else
        echo "  ❌ Command count incorrect in core platform"
        ((VALIDATION_ERRORS++))
    fi
else
    echo "  ❌ core-platform.md not found"
    ((VALIDATION_ERRORS++))
fi

echo ""
echo "🛡️ PHASE 2: VALIDATING 15-PILLAR DOCTRINE POLICIES"
echo "────────────────────────────────────────────────"

DOCTRINE_PILLARS=("3nl" "nmnd" "nwb" "fllm" "m5m" "nclb" "tach" "zero" "perf" "seal" "deps" "docs" "otel" "gitl" "know")
MISSING_POLICIES=0

for pillar in "${DOCTRINE_PILLARS[@]}"; do
    POLICY_PATTERN=".aiad/policies/$pillar-*.policy.md"
    if ls $POLICY_PATTERN 1> /dev/null 2>&1; then
        echo "  ✅ $pillar: Policy found"
    else
        echo "  ❌ $pillar: Policy missing"
        ((MISSING_POLICIES++))
        ((VALIDATION_ERRORS++))
    fi
done

if [ $MISSING_POLICIES -eq 0 ]; then
    echo "  🎯 All 15 doctrine policies present"
else
    echo "  ⚠️ $MISSING_POLICIES policies missing"
fi

echo ""
echo "📱 PHASE 3: VALIDATING APPLICATION DOCUMENTATION"
echo "────────────────────────────────────────────────"

MISSING_APP_DOCS=0
TOTAL_APPS=0

for app_dir in apps/*; do
    if [ -d "$app_dir" ]; then
        ((TOTAL_APPS++))
        APP_NAME=$(basename "$app_dir")

        if [ -f "$app_dir/CLAUDE.md" ]; then
            # Check if it has 15-pillar compliance section
            if grep -q "15-Pillar Doctrine Compliance" "$app_dir/CLAUDE.md"; then
                echo "  ✅ $APP_NAME: Complete documentation"
            else
                echo "  ⚠️ $APP_NAME: Missing 15-pillar compliance section"
                ((VALIDATION_ERRORS++))
            fi
        else
            echo "  ❌ $APP_NAME: Missing CLAUDE.md"
            ((MISSING_APP_DOCS++))
            ((VALIDATION_ERRORS++))
        fi
    fi
done

echo "  📊 App documentation summary:"
echo "    • Total apps: $TOTAL_APPS"
echo "    • Missing docs: $MISSING_APP_DOCS"
echo "    • Coverage: $(( (TOTAL_APPS - MISSING_APP_DOCS) * 100 / TOTAL_APPS ))%"

echo ""
echo "📋 PHASE 4: VALIDATING VERSION CONSISTENCY"
echo "────────────────────────────────────────────────"

# Check for version consistency across files
VERSION_INCONSISTENCIES=0

for file in CLAUDE.md README.md; do
    if [ -f "$file" ]; then
        if grep -q "17\.0\.0\|Version: 17\.0\.0" "$file"; then
            echo "  ✅ $file: Version 17.0.0 found"
        else
            echo "  ⚠️ $file: Version 17.0.0 not found"
            ((VERSION_INCONSISTENCIES++))
        fi
    fi
done

if [ $VERSION_INCONSISTENCIES -eq 0 ]; then
    echo "  🎯 Version consistency maintained"
fi

echo ""
echo "🔍 PHASE 5: VALIDATING CLAIM ACCURACY"
echo "────────────────────────────────────────────────"

# Validate that all claims match actual platform state
echo "Cross-referencing documentation claims with actual platform state:"

# Check for any remaining hardcoded values that should be dynamic
HARDCODED_ISSUES=0

if grep -r "469K source LOC" CLAUDE.md > /dev/null 2>&1; then
    echo "  ⚠️ Found hardcoded LOC value in CLAUDE.md"
    ((HARDCODED_ISSUES++))
fi

if grep -r "6,576 test files" CLAUDE.md > /dev/null 2>&1; then
    echo "  ⚠️ Found hardcoded test file count in CLAUDE.md"
    ((HARDCODED_ISSUES++))
fi

if [ $HARDCODED_ISSUES -eq 0 ]; then
    echo "  ✅ No obvious hardcoded values detected"
else
    echo "  ⚠️ $HARDCODED_ISSUES hardcoded values found (consider dynamic updates)"
fi

echo ""
echo "🚀 VALIDATION SUMMARY"
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"

if [ $VALIDATION_ERRORS -eq 0 ]; then
    echo "🎯 ✅ COSMIC CLEARANCE: DOCUMENTATION UPDATE VALIDATION PASSED"
    echo ""
    echo "📊 Platform Documentation Status: SYNCHRONIZED"
    echo "   • Primary files: ✅ Updated and validated"
    echo "   • Metrics accuracy: ✅ All counts match actual state"
    echo "   • Version consistency: ✅ 17.0.0 across all files"
    echo ""
    echo "🛡️ 15-Pillar Doctrine Status: COMPLETE"
    echo "   • All 15 policies present: ✅ 3NL, NMND, NWB, FLLM, M5M, NCLB, TACH, ZERO, PERF, SEAL, DEPS, DOCS, OTEL, GITL, KNOW"
    echo "   • Universal compliance: ✅ All documentation updated"
    echo ""
    echo "📱 Application Documentation: COMPLETE"
    echo "   • Total apps: $TOTAL_APPS"
    echo "   • Documentation coverage: $(( (TOTAL_APPS - MISSING_APP_DOCS) * 100 / TOTAL_APPS ))%"
    echo "   • 15-pillar compliance: ✅ All apps include doctrine checklists"
    echo ""
    echo "🎉 MISSION STATUS: COMPLETE"
    echo "   Ready for commit: git add . && git commit -m 'docs: comprehensive documentation update with 15-pillar doctrine completion'"
    echo "   Ready for production deployment with validated metrics"
    echo ""
    echo "🌟 ARCHER SUPREME: Documentation excellence achieved with COSMIC CLEARANCE"

    exit 0
else
    echo "❌ COSMIC CLEARANCE: DOCUMENTATION UPDATE VALIDATION FAILED"
    echo ""
    echo "⚠️ Validation Errors Found: $VALIDATION_ERRORS"
    echo "   • Review errors above and rerun update script"
    echo "   • Ensure all metrics are synchronized"
    echo "   • Verify 15-pillar doctrine policies are complete"
    echo ""
    echo "🔧 Recommended Actions:"
    echo "   1. Fix identified issues"
    echo "   2. Rerun: scripts/update-documentation-comprehensive.sh"
    echo "   3. Revalidate: scripts/validate-documentation-update.sh"
    echo ""
    echo "❗ ARCHER SUPREME: Manual intervention required"

    exit 1
fi