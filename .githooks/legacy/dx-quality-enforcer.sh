#!/usr/bin/env bash
set -euo pipefail

# DX QUALITY ENFORCER v1.0
# Strict developer experience quality gate enforcement
# Classification: COSMIC CLEARANCE - Production Grade

set -euo pipefail

echo "🎯 DX QUALITY ENFORCER v1.0"
echo "Classification: STRICT MODE"
echo "Enforcement: PRODUCTION GRADE"
echo ""

# Colors
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
CYAN='\033[0;36m'
NC='\033[0m'

# Configuration - STRICT THRESHOLDS
MAX_CREDO_WARNINGS_LIB=0
MAX_UNSAFE_MAP_ACCESS=0
MAX_LENGTH_ANTIPATTERN=0
MAX_PROCESS_SLEEP=0
MAX_STRING_TO_ATOM=0
MAX_GENSERVER_NO_TIMEOUT=10

# Track violations
total_violations=0
critical_violations=0

# Get staged Elixir files
staged_files=$(git diff --cached --name-only --diff-filter=ACM | grep -E '\.(ex|exs)$' || echo "")

if [ -z "$staged_files" ]; then
    echo -e "${GREEN}✅ No Elixir files staged - DX check skipped${NC}"
    exit 0
fi

file_count=$(echo "$staged_files" | wc -l | tr -d ' ')
echo -e "${BLUE}📁 Analyzing ${file_count} staged Elixir files...${NC}"
echo ""

# ===========================================================================
# Check Functions
# ===========================================================================

check_unsafe_map_access() {
    local file="$1"
    local count=0

    if [[ "$file" == *"/lib/"* ]]; then
        count=$(grep -c '\[:[a-z_][a-z0-9_]*\]' "$file" 2>/dev/null || echo "0")
        # Exclude safe patterns
        safe=$(grep '\[:[a-z_][a-z0-9_]*\]' "$file" 2>/dev/null | grep -cE 'assigns\[|params\[|opts\[|socket\.assigns\[|conn\.assigns\[' || echo "0")
        count=$((count - safe))
        count=$((count < 0 ? 0 : count))
    fi

    if [ "$count" -gt 0 ]; then
        echo -e "${RED}❌ UNSAFE MAP ACCESS: $file ($count)${NC}"
        grep -n '\[:[a-z_][a-z0-9_]*\]' "$file" 2>/dev/null | grep -vE 'assigns\[|params\[|opts\[' | head -3 | \
            sed "s/^/   ${YELLOW}→${NC} /"
        echo -e "${CYAN}   💡 Use Map.get(map, :key) or Map.get(map, :key, default)${NC}"
        total_violations=$((total_violations + count))
    fi
}

check_length_antipattern() {
    local file="$1"
    local count=0

    count=$(grep -cE 'length\([^)]+\)\s*(>|==|!=|>=|<=)\s*0' "$file" 2>/dev/null || echo "0")

    if [ "$count" -gt 0 ]; then
        echo -e "${RED}❌ LENGTH ANTI-PATTERN: $file ($count)${NC}"
        grep -nE 'length\([^)]+\)\s*(>|==|!=|>=|<=)\s*0' "$file" 2>/dev/null | head -3 | \
            sed "s/^/   ${YELLOW}→${NC} /"
        echo -e "${CYAN}   💡 Use Enum.empty?(list) or pattern match [_ | _] = list${NC}"
        total_violations=$((total_violations + count))
    fi
}

check_process_sleep() {
    local file="$1"
    local count=0

    if [[ "$file" == *"/lib/"* ]]; then
        count=$(grep -cE 'Process\.sleep|:timer\.sleep' "$file" 2>/dev/null || echo "0")
    fi

    if [ "$count" -gt 0 ]; then
        echo -e "${RED}❌ PROCESS.SLEEP IN LIB: $file ($count)${NC}"
        grep -nE 'Process\.sleep|:timer\.sleep' "$file" 2>/dev/null | head -3 | \
            sed "s/^/   ${YELLOW}→${NC} /"
        echo -e "${CYAN}   💡 Use Process.send_after/3 or exponential backoff${NC}"
        critical_violations=$((critical_violations + count))
        total_violations=$((total_violations + count))
    fi
}

check_string_to_atom() {
    local file="$1"
    local count=0

    if [[ "$file" == *"/lib/"* ]]; then
        # Count String.to_atom but not String.to_existing_atom
        count=$(grep -c 'String\.to_atom(' "$file" 2>/dev/null || echo "0")
        existing=$(grep -c 'String\.to_existing_atom(' "$file" 2>/dev/null || echo "0")
        count=$((count - existing))
        count=$((count < 0 ? 0 : count))
    fi

    if [ "$count" -gt 0 ]; then
        echo -e "${RED}🚨 STRING.TO_ATOM (MEMORY LEAK): $file ($count)${NC}"
        grep -n 'String\.to_atom(' "$file" 2>/dev/null | grep -v 'to_existing_atom' | head -3 | \
            sed "s/^/   ${YELLOW}→${NC} /"
        echo -e "${CYAN}   💡 Use String.to_existing_atom/1 with atom whitelist${NC}"
        critical_violations=$((critical_violations + count))
        total_violations=$((total_violations + count))
    fi
}

check_genserver_no_timeout() {
    local file="$1"
    local count=0

    if [[ "$file" == *"/lib/"* ]]; then
        # Match GenServer.call(x, y) without third timeout argument
        count=$(grep -cE 'GenServer\.call\([^,)]+,\s*[^,)]+\)\s*$' "$file" 2>/dev/null || echo "0")
    fi

    if [ "$count" -gt 0 ]; then
        echo -e "${YELLOW}⚠️  GENSERVER NO TIMEOUT: $file ($count)${NC}"
        grep -nE 'GenServer\.call\([^,)]+,\s*[^,)]+\)\s*$' "$file" 2>/dev/null | head -3 | \
            sed "s/^/   ${YELLOW}→${NC} /"
        echo -e "${CYAN}   💡 Add timeout: GenServer.call(server, msg, 5_000)${NC}"
        # Warning only, don't add to violations
    fi
}

check_security_patterns() {
    local file="$1"
    local count=0

    if [[ "$file" == *"/lib/"* ]]; then
        # Check for hardcoded secrets
        secrets=$(grep -ciE '(password|secret|api_key|token)\s*[:=]\s*"[^"]{8,}"' "$file" 2>/dev/null || echo "0")

        # Check for SQL injection patterns
        sql_inj=$(grep -c 'Repo\.\(query\|query!\)\s*(\s*".*#{' "$file" 2>/dev/null || echo "0")

        # Check for Code.eval patterns
        code_eval=$(grep -cE 'Code\.(eval_string|eval_quoted|eval_file)' "$file" 2>/dev/null || echo "0")

        count=$((secrets + sql_inj + code_eval))
    fi

    if [ "$count" -gt 0 ]; then
        echo -e "${RED}🚨 SECURITY VIOLATION: $file ($count)${NC}"

        if [ "$secrets" -gt 0 ]; then
            echo -e "   ${RED}→ Hardcoded secrets detected${NC}"
        fi
        if [ "$sql_inj" -gt 0 ]; then
            echo -e "   ${RED}→ SQL injection pattern detected${NC}"
        fi
        if [ "$code_eval" -gt 0 ]; then
            echo -e "   ${RED}→ Code.eval pattern detected${NC}"
        fi

        critical_violations=$((critical_violations + count))
        total_violations=$((total_violations + count))
    fi
}

# ===========================================================================
# Main Analysis Loop
# ===========================================================================

echo -e "${CYAN}🔍 Running DX quality analysis...${NC}"
echo ""

while IFS= read -r file; do
    if [[ -n "$file" && -f "$file" ]]; then
        check_unsafe_map_access "$file"
        check_length_antipattern "$file"
        check_process_sleep "$file"
        check_string_to_atom "$file"
        check_genserver_no_timeout "$file"
        check_security_patterns "$file"
    fi
done <<< "$staged_files"

# ===========================================================================
# Summary
# ===========================================================================

echo ""
echo -e "${CYAN}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${NC}"
echo -e "${CYAN}📊 DX QUALITY ENFORCER SUMMARY${NC}"
echo -e "${CYAN}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${NC}"
echo ""
echo -e "${BLUE}📈 Violation Summary:${NC}"
echo -e "   Total violations: ${total_violations}"
echo -e "   Critical violations: ${critical_violations}"
echo ""

# Calculate QDP impact (2 points per violation)
qdp_impact=$((total_violations * 2))
echo -e "${BLUE}💰 QDP Impact: ${qdp_impact} points${NC}"
echo ""

# Decision logic
if [ "$critical_violations" -gt 0 ]; then
    echo -e "${RED}🚨 COMMIT BLOCKED - CRITICAL DX VIOLATIONS${NC}"
    echo -e "${RED}   Critical violations must be fixed before commit${NC}"
    echo ""
    echo -e "${YELLOW}🔧 Quick Fix Commands:${NC}"
    echo -e "${YELLOW}   mix quality.dx --verbose  # See detailed violations${NC}"
    echo -e "${YELLOW}   mix quality.memory_safety # Fix String.to_atom${NC}"
    echo -e "${YELLOW}   mix quality.timing_patterns # Fix Process.sleep${NC}"
    exit 1
elif [ "$total_violations" -gt 5 ]; then
    echo -e "${RED}🚨 COMMIT BLOCKED - TOO MANY DX VIOLATIONS${NC}"
    echo -e "${RED}   Found ${total_violations} violations (max: 5)${NC}"
    echo ""
    echo -e "${YELLOW}🔧 Quick Fix Commands:${NC}"
    echo -e "${YELLOW}   mix quality.dx --verbose  # See detailed violations${NC}"
    echo -e "${YELLOW}   mix quality.unsafe_map_access # Fix map access${NC}"
    exit 1
else
    echo -e "${GREEN}✅ DX QUALITY CHECK PASSED${NC}"
    echo -e "${GREEN}   Violations: ${total_violations}/5 (within threshold)${NC}"
    exit 0
fi
