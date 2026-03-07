#!/bin/bash
set -euo pipefail

# Agent Reference Validation Script
# Purpose: Validate all agent references in the codebase
# Version: 1.0.0
# Date: 2025-11-26

set -Eeuo pipefail

echo "🔍 Agent Reference Validation"
echo "=============================="

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# Function to check if agent exists in registry
check_agent_exists() {
    local agent_name="$1"
    local available_agents="$2"

    if echo "$available_agents" | grep -q "\b$agent_name\b"; then
        return 0  # Agent exists
    else
        return 1  # Agent not found
    fi
}

# Function to extract agent name from various reference patterns
extract_agent_names() {
    local file="$1"

    # Look for different patterns:
    # 1. subagent_type: "agent-name"
    # 2. Task tool usage with agent names
    # 3. Agent references in markdown

    grep -oE "(subagent_type[[:space:]]*:[[:space:]]*[\"']([^\"']+)[\"'])" "$file" 2>/dev/null | \
        sed -E 's/.*subagent_type[[:space:]]*:[[:space:]]*[\"'\''"]([^\"'\'']+)[\"'\''"].*/\1/' || true

    grep -oE "Task.*subagent_type.*[\"']([^\"']+)[\"']" "$file" 2>/dev/null | \
        sed -E 's/.*[\"'\''"]([^\"'\'']+)[\"'\''"]/\1/' || true
}

# Get available agents from error message pattern (this would need to be updated)
# For now, let's use the AIAD index
echo "📋 Step 1: Rebuilding AIAD index..."
if [ -f ".aiad/bin/aiad" ]; then
    ./.aiad/bin/aiad index > /dev/null 2>&1
    echo -e "${GREEN}✓${NC} AIAD index rebuilt"
else
    echo -e "${YELLOW}⚠${NC} AIAD indexer not found, skipping index rebuild"
fi

# Extract available agents from Claude Code (this is approximate)
available_agents="general-purpose,statusline-setup,Explore,Plan,claude-code-guide,cross-domain-integration-orchestrator,performance-optimization-conductor,archer-supreme,supreme-commander,strategic-command,tactical-command,alpha-squad-critical-ops,bravo-squad-intelligence"

echo "📋 Step 2: Scanning for agent references..."

# Find all relevant files
file_patterns=(
    "*.md"
    "*.ex"
    "*.exs"
    "*.json"
)

errors=0
warnings=0

# Scan files for agent references
for pattern in "${file_patterns[@]}"; do
    while IFS= read -r -d '' file; do
        if [ -f "$file" ] && [ -r "$file" ]; then
            agent_names=$(extract_agent_names "$file")

            if [ -n "$agent_names" ]; then
                echo -e "${BLUE}📄 Checking:${NC} $file"

                while IFS= read -r agent_name; do
                    if [ -n "$agent_name" ]; then
                        if check_agent_exists "$agent_name" "$available_agents"; then
                            echo -e "  ${GREEN}✓${NC} Agent '$agent_name' found"
                        else
                            echo -e "  ${RED}✗${NC} Agent '$agent_name' NOT FOUND"

                            # Suggest alternatives
                            case "$agent_name" in
                                *charlie-squad*cross-domain*)
                                    echo -e "    ${YELLOW}💡 Suggestion:${NC} Use 'cross-domain-integration-orchestrator' instead"
                                    ;;
                                *optimization* | *performance*)
                                    echo -e "    ${YELLOW}💡 Suggestion:${NC} Use 'performance-optimization-conductor'"
                                    ;;
                                *integration*)
                                    echo -e "    ${YELLOW}💡 Suggestion:${NC} Use 'cross-domain-integration-orchestrator'"
                                    ;;
                                *)
                                    echo -e "    ${YELLOW}💡 Suggestion:${NC} Use 'general-purpose' or check available agents list"
                                    ;;
                            esac

                            errors=$((errors + 1))
                        fi
                    fi
                done <<< "$agent_names"
            fi
        fi
    done < <(find . -name "$pattern" -not -path "./.git/*" -not -path "./deps/*" -not -path "./_build/*" -print0 2>/dev/null)
done

echo ""
echo "📊 Step 3: Validation Summary"
echo "=============================="

if [ $errors -eq 0 ]; then
    echo -e "${GREEN}✅ All agent references are valid!${NC}"
    exit 0
else
    echo -e "${RED}❌ Found $errors invalid agent reference(s)${NC}"
    echo ""
    echo "🔧 Quick Fix Guide:"
    echo "1. Check .claude/docs/AGENT-REFERENCE-GUIDE.md for correct names"
    echo "2. Use exact agent names from available agents list"
    echo "3. Common fixes:"
    echo "   - charlie-squad-cross-domain-integration-optimization → cross-domain-integration-orchestrator"
    echo "   - {custom-name} → general-purpose (for general tasks)"
    echo "   - {exploration-task} → Explore"
    echo ""
    exit 1
fi