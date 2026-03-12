#!/bin/bash
# Universal Agent Doctrine Enforcement Update Script
# Adds 3NL + NMND + NWB enforcement to all AIAD agents

echo "🚨 Updating ALL agents with Universal Doctrine Enforcement (3NL + NMND + NWB)..."

# Colors
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[0;33m'
CYAN='\033[0;36m'
BLUE='\033[0;34m'
PURPLE='\033[0;35m'
NC='\033[0m'

AGENTS_DIR=".aiad/agents"
BACKUP_DIR=".aiad/agents/.backup-$(date +%Y%m%d-%H%M%S)"
UPDATED_COUNT=0
TOTAL_COUNT=0

# Create backup directory
mkdir -p "$BACKUP_DIR"
echo -e "${CYAN}📁 Created backup directory: $BACKUP_DIR${NC}"

# The doctrine enforcement block to be added
read -r -d '' DOCTRINE_BLOCK << 'EOF'

## Universal Doctrine Enforcement (MANDATORY)

**3NL + NMND + NWB COMPLIANCE REQUIRED**

```yaml
universal_doctrine_enforcement:
  3nl_architecture:
    L1_logic: "Formal verification + quality gates mandatory"
    L2_neural: "Agent coordination + mycelial propagation required"
    L3_linguistic: "Stack conversation + context management enforced"
    integration: "Cross-layer validation automatic"

  nmnd_compliance:
    no_mercy: "Zero tolerance for quality violations"
    no_doubts: "Decisive execution without hesitation"
    enforcement: "100% complete implementations only"
    verification: "All outputs formally validated"

  nwb_permanence:
    permanent_solutions: "No temporary implementations"
    no_rollbacks: "Forward-only evolution enforced"
    clean_breaks: "No backwards compatibility layers"
    progressive_enhancement: "Irreversible improvements only"

  enforcement_level: "MANDATORY"
  bypass_allowed: false
  violation_response: "IMMEDIATE_CORRECTION"
  compliance_verification: "AUTOMATIC"
```

### Doctrine Integration Requirements

- **Every response** must comply with all three doctrines simultaneously
- **Every analysis** must include L1 formal validation + L2 coordination + L3 communication
- **Every solution** must be permanent, complete, and formally verified
- **Every decision** must be decisive, evidence-based, and irreversible
- **Every evolution** must strengthen the system without rollback capability

### Compliance Verification

This agent MUST operate under **Universal Doctrine Enforcement**:
- ✅ **3NL Architecture**: All three layers active simultaneously
- ✅ **NMND Execution**: Zero tolerance + decisive action
- ✅ **NWB Permanence**: Forward-only + permanent solutions
- ✅ **Integration**: Cross-layer validation + real-time compliance
EOF

# Function to check if agent already has doctrine enforcement
has_doctrine_enforcement() {
  local file="$1"
  if grep -q "Universal Doctrine Enforcement\|3NL + NMND + NWB" "$file"; then
    return 0 # Already has enforcement
  else
    return 1 # Needs enforcement
  fi
}

# Function to add doctrine enforcement to an agent
add_doctrine_enforcement() {
  local file="$1"
  local backup_file="$BACKUP_DIR/$(basename "$file")"

  # Create backup
  cp "$file" "$backup_file"

  # Find the insertion point (after the last ```agent-spec yaml block)
  local insert_line

  # Look for the end of the agent-spec block
  insert_line=$(grep -n "^```$" "$file" | tail -1 | cut -d: -f1)

  if [ -z "$insert_line" ]; then
    # Fallback: insert after Purpose section if no agent-spec found
    insert_line=$(grep -n "^## Purpose" "$file" | head -1 | cut -d: -f1)
    if [ -n "$insert_line" ]; then
      insert_line=$((insert_line + 10)) # Add some buffer after Purpose section
    else
      # Final fallback: insert at line 50
      insert_line=50
    fi
  else
    # Insert right after the agent-spec block
    insert_line=$((insert_line + 2))
  fi

  # Create temporary file with doctrine enforcement added
  {
    head -n "$insert_line" "$file"
    echo "$DOCTRINE_BLOCK"
    echo ""
    tail -n +"$((insert_line + 1))" "$file"
  } > "${file}.tmp"

  # Replace original with updated version
  mv "${file}.tmp" "$file"

  echo -e "${GREEN}✅ Updated: $(basename "$file")${NC}"
  UPDATED_COUNT=$((UPDATED_COUNT + 1))
}

# Function to process all agents
process_agents() {
  if [ ! -d "$AGENTS_DIR" ]; then
    echo -e "${RED}❌ Error: $AGENTS_DIR directory not found${NC}"
    exit 1
  fi

  echo -e "${CYAN}🔍 Processing agents in $AGENTS_DIR...${NC}"

  # Process all .agent.md files
  for agent_file in "$AGENTS_DIR"/*.agent.md; do
    if [ -f "$agent_file" ]; then
      TOTAL_COUNT=$((TOTAL_COUNT + 1))

      echo -e "${BLUE}📋 Processing: $(basename "$agent_file")${NC}"

      if has_doctrine_enforcement "$agent_file"; then
        echo -e "${YELLOW}⚠️  Already has doctrine enforcement: $(basename "$agent_file")${NC}"
      else
        add_doctrine_enforcement "$agent_file"
      fi
    fi
  done
}

# Function to update agent specs with doctrine enforcement
update_agent_specs() {
  echo -e "${PURPLE}🔧 Adding doctrine enforcement to agent specifications...${NC}"

  for agent_file in "$AGENTS_DIR"/*.agent.md; do
    if [ -f "$agent_file" ]; then
      # Add enforcement block to agent-spec if not present
      if grep -q "agent-spec:" "$agent_file" && ! grep -q "universal_doctrine:" "$agent_file"; then
        # Find the agent-spec block and add enforcement
        sed -i.bak '/^```agent-spec yaml$/,/^```$/ {
          /^```$/i\
\
  enforcement:\
    universal_doctrine: "3NL+NMND+NWB"\
    compliance_level: "MANDATORY"\
    violation_response: "IMMEDIATE_CORRECTION"
        }' "$agent_file"

        # Clean up backup file
        rm -f "${agent_file}.bak"

        echo -e "${GREEN}🔧 Updated agent-spec: $(basename "$agent_file")${NC}"
      fi
    fi
  done
}

# Function to validate all updates
validate_updates() {
  echo -e "${CYAN}🔍 Validating doctrine enforcement updates...${NC}"

  local validation_errors=0

  for agent_file in "$AGENTS_DIR"/*.agent.md; do
    if [ -f "$agent_file" ]; then
      if ! has_doctrine_enforcement "$agent_file"; then
        echo -e "${RED}❌ Missing doctrine enforcement: $(basename "$agent_file")${NC}"
        validation_errors=$((validation_errors + 1))
      fi
    fi
  done

  if [ $validation_errors -eq 0 ]; then
    echo -e "${GREEN}✅ All agents have doctrine enforcement${NC}"
    return 0
  else
    echo -e "${RED}❌ $validation_errors agents missing doctrine enforcement${NC}"
    return 1
  fi
}

# Main execution
main() {
  echo -e "${CYAN}========================================${NC}"
  echo -e "${CYAN}  UNIVERSAL DOCTRINE ENFORCEMENT      ${NC}"
  echo -e "${CYAN}  AGENT UPDATE OPERATION               ${NC}"
  echo -e "${CYAN}  3NL + NMND + NWB INTEGRATION         ${NC}"
  echo -e "${CYAN}========================================${NC}"

  # Process all agents
  process_agents

  # Update agent specifications
  update_agent_specs

  # Validate updates
  validate_updates

  echo -e "${CYAN}========================================${NC}"
  echo -e "${GREEN}📊 UPDATE SUMMARY:                    ${NC}"
  echo -e "${GREEN}   Total Agents: $TOTAL_COUNT                   ${NC}"
  echo -e "${GREEN}   Updated: $UPDATED_COUNT                      ${NC}"
  echo -e "${GREEN}   Backup Location: $BACKUP_DIR        ${NC}"
  echo -e "${CYAN}========================================${NC}"

  if [ $UPDATED_COUNT -gt 0 ]; then
    echo -e "${GREEN}✅ All agents now enforce Universal Doctrine (3NL + NMND + NWB)${NC}"
    echo -e "${YELLOW}💾 Backups saved in: $BACKUP_DIR${NC}"
    echo -e "${CYAN}🔄 Run 'git status' to see changes${NC}"
  else
    echo -e "${YELLOW}⚠️  No agents needed updating (all already compliant)${NC}"
  fi
}

# Execute main function
main