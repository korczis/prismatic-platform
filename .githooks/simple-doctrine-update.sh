#!/bin/bash
# Simple Universal Doctrine Enforcement Update for Agents

echo "🚨 Adding Universal Doctrine Enforcement to agents..."

# Create a temporary doctrine file
cat > /tmp/doctrine_block.md << 'EOF'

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

# Counter
updated=0

# Process first 10 agents as a test
for agent in .aiad/agents/*.agent.md; do
  if [ $updated -ge 10 ]; then
    break
  fi

  if [ -f "$agent" ]; then
    # Check if already has doctrine enforcement
    if ! grep -q "Universal Doctrine Enforcement" "$agent"; then
      echo "Updating: $(basename "$agent")"

      # Create backup
      cp "$agent" "${agent}.backup"

      # Find insertion point after agent-spec block
      if grep -q "^```$" "$agent"; then
        # Insert after last ``` block
        line=$(grep -n "^```$" "$agent" | tail -1 | cut -d: -f1)
        {
          head -n "$line" "$agent"
          cat /tmp/doctrine_block.md
          echo ""
          tail -n +"$((line + 1))" "$agent"
        } > "${agent}.new"

        mv "${agent}.new" "$agent"
        updated=$((updated + 1))
      fi
    else
      echo "Already has doctrine: $(basename "$agent")"
    fi
  fi
done

# Clean up
rm -f /tmp/doctrine_block.md

echo "✅ Updated $updated agents with Universal Doctrine Enforcement"