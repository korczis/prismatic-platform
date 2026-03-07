#!/bin/bash
set -euo pipefail
# Nabla Infinity Integration Propagation Script
# Adds nabla_integration blocks to AIAD agents
# Version: 1.0.0
# Authority: SUPREME COMMAND

set -Eeuo pipefail

# Configuration
AGENTS_DIR=".aiad/agents"
DRY_RUN="${DRY_RUN:-true}"
VERBOSE="${VERBOSE:-false}"

# Colors
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# Counters
TOTAL=0
UPDATED=0
SKIPPED=0
ERRORS=0

echo -e "${BLUE}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${NC}"
echo -e "${BLUE}  ∇∞ NABLA INFINITY INTEGRATION PROPAGATION${NC}"
echo -e "${BLUE}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${NC}"
echo ""

if [ "$DRY_RUN" = "true" ]; then
    echo -e "${YELLOW}⚠️  DRY RUN MODE - No changes will be made${NC}"
    echo -e "${YELLOW}   Set DRY_RUN=false to apply changes${NC}"
    echo ""
fi

# Nabla integration block template
NABLA_BLOCK='
## Nabla Integration

```yaml
nabla_integration:
  epistemic_awareness: true
  confidence_threshold: 0.80
  axiom_compliance: mandatory
  trinity_gate: enabled
  transition_protocol: "nmnd"
```
'

# Function to check if agent has nabla_integration
has_nabla_integration() {
    local file="$1"
    grep -q "nabla_integration:" "$file" 2>/dev/null
}

# Function to check if agent has agent-spec
has_agent_spec() {
    local file="$1"
    grep -q "agent-spec:" "$file" 2>/dev/null
}

# Function to add nabla integration block
add_nabla_integration() {
    local file="$1"
    local agent_name=$(basename "$file" .agent.md)

    # Find insertion point (after enforcement block or at end of spec section)
    if grep -q "^## Enforcement" "$file"; then
        # Insert after enforcement section
        if [ "$DRY_RUN" = "false" ]; then
            # Use awk to insert after ## Enforcement section
            awk '/^## Enforcement/{found=1} found && /^## [^E]/{print "'"$NABLA_BLOCK"'"; found=0} {print}' "$file" > "$file.tmp" && mv "$file.tmp" "$file"
        fi
        return 0
    elif grep -q "^## Capabilities" "$file"; then
        # Insert before capabilities
        if [ "$DRY_RUN" = "false" ]; then
            sed -i '' '/^## Capabilities/i\
'"$NABLA_BLOCK"'
' "$file" 2>/dev/null || sed -i '/^## Capabilities/i\'"$NABLA_BLOCK"'' "$file"
        fi
        return 0
    else
        # Append at end
        if [ "$DRY_RUN" = "false" ]; then
            echo "$NABLA_BLOCK" >> "$file"
        fi
        return 0
    fi
}

# Process each agent file
echo -e "${BLUE}Processing agents in ${AGENTS_DIR}...${NC}"
echo ""

for agent_file in "$AGENTS_DIR"/*.agent.md; do
    [ -f "$agent_file" ] || continue

    TOTAL=$((TOTAL + 1))
    agent_name=$(basename "$agent_file" .agent.md)

    # Check if already has nabla_integration
    if has_nabla_integration "$agent_file"; then
        if [ "$VERBOSE" = "true" ]; then
            echo -e "${GREEN}✓${NC} $agent_name - already has nabla_integration"
        fi
        SKIPPED=$((SKIPPED + 1))
        continue
    fi

    # Check if has agent-spec (required for proper integration)
    if ! has_agent_spec "$agent_file"; then
        if [ "$VERBOSE" = "true" ]; then
            echo -e "${YELLOW}⚠${NC} $agent_name - missing agent-spec block"
        fi
        SKIPPED=$((SKIPPED + 1))
        continue
    fi

    # Add nabla integration
    if add_nabla_integration "$agent_file"; then
        if [ "$DRY_RUN" = "true" ]; then
            echo -e "${BLUE}→${NC} $agent_name - would add nabla_integration"
        else
            echo -e "${GREEN}✓${NC} $agent_name - nabla_integration added"
        fi
        UPDATED=$((UPDATED + 1))
    else
        echo -e "${RED}✗${NC} $agent_name - error adding nabla_integration"
        ERRORS=$((ERRORS + 1))
    fi
done

echo ""
echo -e "${BLUE}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${NC}"
echo -e "${BLUE}  PROPAGATION SUMMARY${NC}"
echo -e "${BLUE}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${NC}"
echo ""
echo -e "  Total agents:     ${TOTAL}"
echo -e "  ${GREEN}Updated:${NC}          ${UPDATED}"
echo -e "  ${YELLOW}Skipped:${NC}          ${SKIPPED}"
echo -e "  ${RED}Errors:${NC}           ${ERRORS}"
echo ""

if [ "$DRY_RUN" = "true" ]; then
    echo -e "${YELLOW}To apply changes, run:${NC}"
    echo -e "  DRY_RUN=false ./scripts/propagate-nabla-integration.sh"
    echo ""
fi

echo -e "${BLUE}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${NC}"
echo -e "${BLUE}  ∇∞ Explore with precision. Execute with confidence.${NC}"
echo -e "${BLUE}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${NC}"

exit $ERRORS
