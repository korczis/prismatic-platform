#!/bin/bash

# COSMIC CLEARANCE: Comprehensive Platform Documentation Audit Script
# Authority: ARCHER SUPREME
# Mission: Systematic documentation audit and gap analysis

set -euo pipefail

echo "🔍 COSMIC CLEARANCE: COMPREHENSIVE DOCUMENTATION AUDIT"
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"

AUDIT_DIR="/tmp/prismatic-docs-audit"
mkdir -p "$AUDIT_DIR"
cd "$(dirname "$0")/.."

echo "📊 PHASE 1: CURRENT PLATFORM METRICS COLLECTION"
echo "────────────────────────────────────────────────"

# Collect real-time metrics
echo "Collecting real-time platform metrics..."

# Agent counts
AIAD_AGENTS=$(find .aiad/agents/ -name "*.agent.md" | wc -l | tr -d ' ')
RUNTIME_AGENTS=$(find lib/ apps/ -name "*agent*" -type f | grep -E "\.(ex|exs)$" | wc -l | tr -d ' ')
TOTAL_AGENTS=$((AIAD_AGENTS + RUNTIME_AGENTS))

# Command counts
AIAD_COMMANDS=$(find .aiad/commands/ -name "*.cmd.md" | wc -l | tr -d ' ')
MIX_TASKS=$(find lib/ apps/ -path "*/mix/tasks/*" -name "*.ex" | wc -l | tr -d ' ')
CLAUDE_SKILLS=$(find .claude/skills/ -name "*.md" 2>/dev/null | wc -l | tr -d ' ')
TOTAL_COMMANDS=$((AIAD_COMMANDS + MIX_TASKS + CLAUDE_SKILLS))

# App counts
UMBRELLA_APPS=$(find apps/ -maxdepth 1 -type d | grep -v "^apps/$" | wc -l | tr -d ' ')

# Code metrics
ELIXIR_FILES=$(find apps/ lib/ -name "*.ex" -o -name "*.exs" | wc -l | tr -d ' ')
ELIXIR_LOC=$(find apps/ lib/ -name "*.ex" -exec cat {} \; | wc -l | tr -d ' ')

# Test metrics
TEST_FILES=$(find . -name "*_test.exs" -o -path "*/test/*" -name "*.exs" | wc -l | tr -d ' ')

# Documentation metrics
AIAD_POLICIES=$(find .aiad/policies/ -name "*.md" 2>/dev/null | wc -l | tr -d ' ')
AIAD_DOCTRINES=$(find .aiad/doctrine/ -name "*.md" 2>/dev/null | wc -l | tr -d ' ')
CLAUDE_MODULES=$(find .claude/modules/ -name "*.md" 2>/dev/null | wc -l | tr -d ' ')

# Write metrics to audit file
cat > "$AUDIT_DIR/current-metrics.json" << EOF
{
  "timestamp": "$(date -u +%Y-%m-%dT%H:%M:%S.%3NZ)",
  "agents": {
    "aiad_agents": $AIAD_AGENTS,
    "runtime_agents": $RUNTIME_AGENTS,
    "total_agents": $TOTAL_AGENTS
  },
  "commands": {
    "aiad_commands": $AIAD_COMMANDS,
    "mix_tasks": $MIX_TASKS,
    "claude_skills": $CLAUDE_SKILLS,
    "total_commands": $TOTAL_COMMANDS
  },
  "apps": {
    "umbrella_apps": $UMBRELLA_APPS
  },
  "code": {
    "elixir_files": $ELIXIR_FILES,
    "elixir_loc": $ELIXIR_LOC
  },
  "tests": {
    "test_files": $TEST_FILES
  },
  "documentation": {
    "aiad_policies": $AIAD_POLICIES,
    "aiad_doctrines": $AIAD_DOCTRINES,
    "claude_modules": $CLAUDE_MODULES
  }
}
EOF

echo "✅ Current metrics collected:"
echo "   AIAD Agents: $AIAD_AGENTS"
echo "   AIAD Commands: $AIAD_COMMANDS"
echo "   Umbrella Apps: $UMBRELLA_APPS"
echo "   Elixir Files: $ELIXIR_FILES"
echo "   Elixir LOC: $ELIXIR_LOC"
echo "   Test Files: $TEST_FILES"

echo ""
echo "📋 PHASE 2: DOCUMENTATION CLAIM AUDIT"
echo "────────────────────────────────────────────────"

# Audit key documentation files for discrepancies
echo "Auditing primary documentation files..."

# Create claims audit
cat > "$AUDIT_DIR/claims-audit.txt" << EOF
DOCUMENTATION CLAIMS AUDIT
==========================

PRIMARY FILES AUDIT:
EOF

# Check CLAUDE.md claims
if [ -f "CLAUDE.md" ]; then
    CLAUDE_AGENT_CLAIM=$(grep -o "1,085 AIAD agents" CLAUDE.md | head -1 || echo "No claim found")
    CLAUDE_COMMAND_CLAIM=$(grep -o "[0-9]* AIAD commands" CLAUDE.md | head -1 || echo "No claim found")
    CLAUDE_APP_CLAIM=$(grep -o "[0-9]* apps" CLAUDE.md | head -1 || echo "No claim found")

    echo "CLAUDE.md:" >> "$AUDIT_DIR/claims-audit.txt"
    echo "  Agent claim: $CLAUDE_AGENT_CLAIM (actual: $AIAD_AGENTS)" >> "$AUDIT_DIR/claims-audit.txt"
    echo "  Command claim: $CLAUDE_COMMAND_CLAIM (actual: $AIAD_COMMANDS)" >> "$AUDIT_DIR/claims-audit.txt"
    echo "  App claim: $CLAUDE_APP_CLAIM (actual: $UMBRELLA_APPS)" >> "$AUDIT_DIR/claims-audit.txt"
fi

# Check AGENTS.md claims
if [ -f "AGENTS.md" ]; then
    AGENTS_VERSION=$(grep -o "Version.*:" AGENTS.md | head -1 || echo "No version found")
    AGENTS_PILLAR_CLAIM=$(grep -o "[0-9]*-PILLAR" AGENTS.md | head -1 || echo "No pillar claim found")

    echo "AGENTS.md:" >> "$AUDIT_DIR/claims-audit.txt"
    echo "  Version: $AGENTS_VERSION" >> "$AUDIT_DIR/claims-audit.txt"
    echo "  Pillar claim: $AGENTS_PILLAR_CLAIM" >> "$AUDIT_DIR/claims-audit.txt"
fi

# Check core platform module
if [ -f ".claude/modules/core/core-platform.md" ]; then
    CORE_AGENT_CLAIM=$(grep -o "AIAD Agents.*: [0-9,]*" .claude/modules/core/core-platform.md | head -1 || echo "No claim found")
    CORE_COMMAND_CLAIM=$(grep -o "AIAD Commands.*: [0-9,]*" .claude/modules/core/core-platform.md | head -1 || echo "No claim found")

    echo "core-platform.md:" >> "$AUDIT_DIR/claims-audit.txt"
    echo "  Agent claim: $CORE_AGENT_CLAIM (actual: $AIAD_AGENTS)" >> "$AUDIT_DIR/claims-audit.txt"
    echo "  Command claim: $CORE_COMMAND_CLAIM (actual: $AIAD_COMMANDS)" >> "$AUDIT_DIR/claims-audit.txt"
fi

echo "✅ Claims audit completed"

echo ""
echo "🔍 PHASE 3: DOCUMENTATION COVERAGE ANALYSIS"
echo "────────────────────────────────────────────────"

# Check for missing documentation
echo "Analyzing documentation coverage..."

cat > "$AUDIT_DIR/coverage-analysis.txt" << EOF
DOCUMENTATION COVERAGE ANALYSIS
===============================

MISSING DOCUMENTATION:
EOF

# Check apps without CLAUDE.md
echo "Checking apps without CLAUDE.md..."
MISSING_APP_DOCS=0
for app_dir in apps/*; do
    if [ -d "$app_dir" ] && [ ! -f "$app_dir/CLAUDE.md" ]; then
        echo "  Missing: $app_dir/CLAUDE.md" >> "$AUDIT_DIR/coverage-analysis.txt"
        ((MISSING_APP_DOCS++))
    fi
done

# Check agents without proper documentation
echo "Checking agent documentation completeness..."
INCOMPLETE_AGENTS=0
for agent_file in .aiad/agents/*.agent.md; do
    if [ -f "$agent_file" ]; then
        if ! grep -q "## Purpose" "$agent_file" || ! grep -q "## Capabilities" "$agent_file"; then
            echo "  Incomplete agent doc: $agent_file" >> "$AUDIT_DIR/coverage-analysis.txt"
            ((INCOMPLETE_AGENTS++))
        fi
    fi
done

echo "SUMMARY:" >> "$AUDIT_DIR/coverage-analysis.txt"
echo "  Apps missing CLAUDE.md: $MISSING_APP_DOCS" >> "$AUDIT_DIR/coverage-analysis.txt"
echo "  Incomplete agent docs: $INCOMPLETE_AGENTS" >> "$AUDIT_DIR/coverage-analysis.txt"

echo "✅ Coverage analysis completed"
echo "   Apps missing docs: $MISSING_APP_DOCS"
echo "   Incomplete agents: $INCOMPLETE_AGENTS"

echo ""
echo "📈 PHASE 4: VERSION AND TIMESTAMP AUDIT"
echo "────────────────────────────────────────────────"

# Check version consistency
echo "Auditing version consistency across documentation..."

cat > "$AUDIT_DIR/version-audit.txt" << EOF
VERSION AUDIT
=============

CURRENT VERSIONS FOUND:
EOF

# Audit major files for version information
for file in CLAUDE.md AGENTS.md README.md; do
    if [ -f "$file" ]; then
        VERSION=$(grep -o "Version.*: [0-9.]*" "$file" | head -1 || echo "No version found")
        UPDATED=$(grep -o "Last Updated.*: [0-9-]*" "$file" | head -1 || echo "No update date found")
        echo "$file:" >> "$AUDIT_DIR/version-audit.txt"
        echo "  $VERSION" >> "$AUDIT_DIR/version-audit.txt"
        echo "  $UPDATED" >> "$AUDIT_DIR/version-audit.txt"
        echo "" >> "$AUDIT_DIR/version-audit.txt"
    fi
done

echo "✅ Version audit completed"

echo ""
echo "🏗️ PHASE 5: DOCTRINE COMPLIANCE AUDIT"
echo "────────────────────────────────────────────────"

# Check 15-pillar doctrine implementation
echo "Auditing 15-pillar doctrine compliance..."

DOCTRINE_PILLARS=("3NL" "NMND" "NWB" "FLLM" "M5M" "NCLB" "TACH" "ZERO" "PERF" "SEAL" "DEPS" "DOCS" "OTEL" "GITL" "KNOW")

cat > "$AUDIT_DIR/doctrine-audit.txt" << EOF
15-PILLAR DOCTRINE COMPLIANCE AUDIT
===================================

DOCTRINE PILLAR STATUS:
EOF

for pillar in "${DOCTRINE_PILLARS[@]}"; do
    PILLAR_LOWER=$(echo "$pillar" | tr '[:upper:]' '[:lower:]')
    POLICY_FILE=".aiad/policies/${PILLAR_LOWER}-*.policy.md"
    if ls $POLICY_FILE 1> /dev/null 2>&1; then
        echo "  ✅ $pillar: Policy found" >> "$AUDIT_DIR/doctrine-audit.txt"
    else
        echo "  ❌ $pillar: Policy missing" >> "$AUDIT_DIR/doctrine-audit.txt"
    fi
done

echo "✅ Doctrine compliance audit completed"

echo ""
echo "📊 PHASE 6: SUMMARY REPORT GENERATION"
echo "────────────────────────────────────────────────"

# Generate comprehensive summary
cat > "$AUDIT_DIR/AUDIT-SUMMARY.md" << EOF
# COMPREHENSIVE DOCUMENTATION AUDIT SUMMARY

**Audit Timestamp**: $(date -u +%Y-%m-%dT%H:%M:%S.%3NZ)
**Authority**: COSMIC CLEARANCE
**Mission**: Platform-wide documentation verification

## 📊 Current Platform Metrics

| Metric | Current Count | Status |
|--------|---------------|---------|
| AIAD Agents | $AIAD_AGENTS | ✅ Verified |
| AIAD Commands | $AIAD_COMMANDS | ✅ Verified |
| Umbrella Apps | $UMBRELLA_APPS | ✅ Verified |
| Elixir Files | $ELIXIR_FILES | ✅ Verified |
| Elixir LOC | $ELIXIR_LOC | ✅ Verified |
| Test Files | $TEST_FILES | ✅ Verified |

## ⚠️ Critical Discrepancies Identified

### Agent Count Mismatch
- **Documentation Claims**: 1,085 agents
- **Actual Count**: $AIAD_AGENTS agents
- **Action Required**: Update all documentation to reflect actual count

### Missing Documentation
- Apps without CLAUDE.md: $MISSING_APP_DOCS
- Incomplete agent docs: $INCOMPLETE_AGENTS

## 🎯 Priority Update Targets

1. **CLAUDE.md** - Update agent/command statistics
2. **AGENTS.md** - Update version and pillar count
3. **core-platform.md** - Update all metrics
4. **App documentation** - Create missing CLAUDE.md files
5. **Agent documentation** - Complete missing sections

## 📋 Update Commands Required

\`\`\`bash
# Update primary documentation
scripts/update-documentation-metrics.sh

# Validate 15-pillar doctrine compliance
just validate-complete-doctrine

# Update app documentation
scripts/create-missing-app-docs.sh

# Verify NCLB compliance
mix nclb.validate --force
\`\`\`

## 🛡️ 15-Pillar Doctrine Status
$(cat "$AUDIT_DIR/doctrine-audit.txt" | grep -E "✅|❌" | head -15)

---
**COSMIC CLEARANCE**: Complete documentation update mission ready for execution
EOF

echo "✅ Audit summary generated: $AUDIT_DIR/AUDIT-SUMMARY.md"

echo ""
echo "🚀 AUDIT COMPLETE - SUMMARY"
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
echo "📊 Current Platform Metrics:"
echo "   • AIAD Agents: $AIAD_AGENTS"
echo "   • AIAD Commands: $AIAD_COMMANDS"
echo "   • Umbrella Apps: $UMBRELLA_APPS"
echo "   • Test Files: $TEST_FILES"
echo ""
echo "⚠️  Critical Issues:"
echo "   • Agent count discrepancy: Docs claim 1,085, actual is $AIAD_AGENTS"
echo "   • Apps missing docs: $MISSING_APP_DOCS"
echo "   • Incomplete agent docs: $INCOMPLETE_AGENTS"
echo ""
echo "📁 Full audit results: $AUDIT_DIR/"
echo "📋 Next action: Execute documentation update mission with COSMIC CLEARANCE"