#!/bin/bash
set -euo pipefail
# Pre-Commit Hook Supreme v2.0
# Comprehensive prevention system for top 10 session violations

set -Eeuo pipefail

# Color codes for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
CYAN='\033[0;36m'
NC='\033[0m' # No Color

echo -e "${CYAN}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${NC}"
echo -e "${CYAN}🏹 ARCHER SUPREME PRE-COMMIT v2.0 - SESSION ANALYSIS PREVENTION${NC}"
echo -e "${CYAN}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${NC}"

# Get staged files
staged_files=$(git diff --cached --name-only --diff-filter=ACM | grep -E '\.(ex|exs)$' | head -100 || echo "")

if [ -z "$staged_files" ]; then
    echo -e "${GREEN}✅ No Elixir files staged for commit${NC}"
    exit 0
fi

echo -e "${BLUE}📁 Analyzing ${#staged_files[@]} staged Elixir files...${NC}"

# Initialize violation counters
total_violations=0
map_access_violations=0
undefined_function_violations=0
process_sleep_violations=0
genserver_timeout_violations=0
float_round_violations=0
phoenix_safe_false_positives=0

# Function to check for unsafe map access (Top #1 issue)
check_unsafe_map_access() {
    local file="$1"
    local violations=$(grep -n '\[:[a-z_][a-z0-9_]*\]' "$file" | grep -v 'Map.get' | grep -v 'assigns\[' | grep -v 'params\[' | grep -v 'opts\[' | wc -l || echo 0)

    if [ "$violations" -gt 0 ]; then
        echo -e "${RED}❌ UNSAFE MAP ACCESS: $file ($violations violations)${NC}"
        grep -n '\[:[a-z_][a-z0-9_]*\]' "$file" | grep -v 'Map.get' | grep -v 'assigns\[' | grep -v 'params\[' | grep -v 'opts\[' | head -5 | \
        sed "s/^/   ${YELLOW}→${NC} /"
        echo -e "${YELLOW}   💡 Replace with: Map.get(map, :key) or Map.get(map, :key, default)${NC}"
        map_access_violations=$((map_access_violations + violations))
        total_violations=$((total_violations + violations))
    fi
}

# Function to check for undefined functions (Top #2 issue)
check_undefined_functions() {
    local file="$1"
    # Check for common undefined function patterns found in sessions
    local patterns=(
        "NutrientFlow\.get_state\(\)"
        "PromptRun\.create_changeset/2"
        "Blackboard\.read_frame"
        "\.simulate_cypher_execution\("
        "SignalBlackboard\.[a-z_]+\("
    )

    for pattern in "${patterns[@]}"; do
        local violations=$(grep -E "$pattern" "$file" | wc -l || echo 0)
        if [ "$violations" -gt 0 ]; then
            echo -e "${RED}❌ LIKELY UNDEFINED FUNCTION: $file${NC}"
            echo -e "${YELLOW}   🔍 Pattern: $pattern${NC}"
            grep -n -E "$pattern" "$file" | head -3 | sed "s/^/   ${YELLOW}→${NC} /"
            undefined_function_violations=$((undefined_function_violations + violations))
            total_violations=$((total_violations + violations))
        fi
    done
}

# Function to check for Process.sleep in lib/ (Top #5 issue)
check_process_sleep() {
    local file="$1"
    if [[ "$file" == *"/lib/"* ]]; then
        local violations=$(grep -n "Process\.sleep\|:timer\.sleep" "$file" | wc -l || echo 0)
        if [ "$violations" -gt 0 ]; then
            echo -e "${RED}❌ PROCESS.SLEEP IN LIB/: $file${NC}"
            grep -n "Process\.sleep\|:timer\.sleep" "$file" | head -3 | sed "s/^/   ${YELLOW}→${NC} /"
            echo -e "${YELLOW}   💡 Replace with: Process.send_after(self(), :retry, delay)${NC}"
            process_sleep_violations=$((process_sleep_violations + violations))
            total_violations=$((total_violations + violations))
        fi
    fi
}

# Function to check for GenServer.call without timeout (Top #7 issue)
check_genserver_timeouts() {
    local file="$1"
    local violations=$(grep -n "GenServer\.call([^,)]*)" "$file" | wc -l || echo 0)
    if [ "$violations" -gt 0 ]; then
        echo -e "${YELLOW}⚠️  GENSERVER WITHOUT TIMEOUT: $file${NC}"
        grep -n "GenServer\.call([^,)]*)" "$file" | head -3 | sed "s/^/   ${YELLOW}→${NC} /"
        echo -e "${YELLOW}   💡 Add timeout: GenServer.call(server, message, 5000)${NC}"
        genserver_timeout_violations=$((genserver_timeout_violations + violations))
        # This is a warning, not a hard violation
    fi
}

# Function to check for Float.round type issues (Top #6 issue)
check_float_round_issues() {
    local file="$1"
    local violations=$(grep -n "Float\.round([^*]" "$file" | grep -v "Float\.round([^*]*\*" | wc -l || echo 0)
    if [ "$violations" -gt 0 ]; then
        echo -e "${YELLOW}⚠️  FLOAT.ROUND TYPE RISK: $file${NC}"
        grep -n "Float\.round(" "$file" | head -3 | sed "s/^/   ${YELLOW}→${NC} /"
        echo -e "${YELLOW}   💡 Ensure float: Float.round(value * 1.0, precision)${NC}"
        float_round_violations=$((float_round_violations + violations))
    fi
}

# Function to check for length() performance anti-pattern (Top #4 issue)
check_length_antipattern() {
    local file="$1"
    local violations=$(grep -n "length([^)]*)\s*>\s*0\|length([^)]*)\s*==\s*0" "$file" | wc -l || echo 0)
    if [ "$violations" -gt 0 ]; then
        echo -e "${YELLOW}⚠️  LENGTH() PERFORMANCE ANTI-PATTERN: $file${NC}"
        grep -n "length([^)]*)\s*>\s*0\|length([^)]*)\s*==\s*0" "$file" | head -3 | sed "s/^/   ${YELLOW}→${NC} /"
        echo -e "${YELLOW}   💡 Use: Enum.empty?(list) or pattern match [_ | _] = list${NC}"
    fi
}

# Function to check for pipe syntax errors (Top #8 issue)
check_pipe_syntax_errors() {
    local file="$1"
    local violations=$(grep -n "|>\s*length()\s*/\s*[0-9]" "$file" | wc -l || echo 0)
    if [ "$violations" -gt 0 ]; then
        echo -e "${RED}❌ INVALID PIPE SYNTAX: $file${NC}"
        grep -n "|>\s*length()\s*/\s*[0-9]" "$file" | head -3 | sed "s/^/   ${YELLOW}→${NC} /"
        echo -e "${YELLOW}   💡 Fix: Extract to variable before division${NC}"
        total_violations=$((total_violations + violations))
    fi
}

# Main analysis loop
echo -e "${BLUE}🔍 Running ARCHER SUPREME analysis on staged files...${NC}\n"

while IFS= read -r file; do
    if [[ -n "$file" && -f "$file" ]]; then
        echo -e "${CYAN}📄 Analyzing: $file${NC}"

        check_unsafe_map_access "$file"
        check_undefined_functions "$file"
        check_process_sleep "$file"
        check_genserver_timeouts "$file"
        check_float_round_issues "$file"
        check_length_antipattern "$file"
        check_pipe_syntax_errors "$file"

        echo ""
    fi
done <<< "$staged_files"

# Summary report
echo -e "${CYAN}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${NC}"
echo -e "${CYAN}📊 ARCHER SUPREME PREVENTION ANALYSIS SUMMARY${NC}"
echo -e "${CYAN}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${NC}"

echo -e "${BLUE}🎯 Top Session Violations Detected:${NC}"
echo -e "   📍 Unsafe Map Access: ${map_access_violations} violations"
echo -e "   📍 Undefined Functions: ${undefined_function_violations} violations"
echo -e "   📍 Process.sleep in lib/: ${process_sleep_violations} violations"
echo -e "   📍 GenServer timeouts: ${genserver_timeout_violations} warnings"
echo -e "   📍 Float.round issues: ${float_round_violations} warnings"

# Calculate QDP impact
qdp_impact=$((map_access_violations * 2 + process_sleep_violations * 2 + undefined_function_violations * 2))

echo ""
echo -e "${BLUE}📈 Quality Debt Points (QDP) Impact:${NC}"
echo -e "   🔥 Critical violations: ${total_violations} = ${qdp_impact} QDP"

# Decision logic based on violation severity
# STRICT MODE: threshold lowered from 5 to 3 for production-grade quality
critical_threshold=3

if [ "$total_violations" -gt "$critical_threshold" ]; then
    echo ""
    echo -e "${RED}🚨 COMMIT BLOCKED - TOO MANY CRITICAL VIOLATIONS${NC}"
    echo -e "${RED}   Found ${total_violations} critical violations (threshold: ${critical_threshold})${NC}"
    echo -e "${YELLOW}   Please fix critical issues before committing${NC}"
    echo ""
    echo -e "${BLUE}🔧 Quick Fix Commands:${NC}"

    if [ "$map_access_violations" -gt 0 ]; then
        echo -e "${YELLOW}   # Fix unsafe map access:${NC}"
        echo -e "${YELLOW}   mix quality.unsafe_map_access --verbose${NC}"
        echo -e "${YELLOW}   # Apply CASCADE pattern transformations${NC}"
    fi

    if [ "$process_sleep_violations" -gt 0 ]; then
        echo -e "${YELLOW}   # Fix Process.sleep violations:${NC}"
        echo -e "${YELLOW}   mix quality.timing_patterns${NC}"
    fi

    if [ "$undefined_function_violations" -gt 0 ]; then
        echo -e "${YELLOW}   # Check for undefined functions:${NC}"
        echo -e "${YELLOW}   mix compile --warnings-as-errors${NC}"
    fi

    exit 1
else
    echo ""
    echo -e "${GREEN}✅ COMMIT APPROVED - Quality standards met${NC}"
    echo -e "${GREEN}   Violations: ${total_violations}/${critical_threshold} (within threshold)${NC}"

    if [ "$genserver_timeout_violations" -gt 0 ] || [ "$float_round_violations" -gt 0 ]; then
        echo ""
        echo -e "${YELLOW}⚠️  RECOMMENDATIONS (non-blocking):${NC}"
        if [ "$genserver_timeout_violations" -gt 0 ]; then
            echo -e "${YELLOW}   - Consider adding timeouts to GenServer.call operations${NC}"
        fi
        if [ "$float_round_violations" -gt 0 ]; then
            echo -e "${YELLOW}   - Verify Float.round receives proper float values${NC}"
        fi
    fi

    exit 0
fi