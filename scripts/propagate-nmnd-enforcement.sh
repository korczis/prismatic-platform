#!/bin/bash
set -euo pipefail
# AIAD Auto-Evolution: NM/ND v2.0.0 Enforcement Propagation Script
# Generated: 2025-12-23
# Purpose: Add NO MERCY, NO DOUBTS enforcement block to all AIAD agents

set -Eeuo pipefail

AGENTS_DIR=".aiad/agents"
DRY_RUN="${DRY_RUN:-false}"
UPDATED=0
SKIPPED=0
FAILED=0

echo "=== NM/ND v2.0.0 ENFORCEMENT PROPAGATION ==="
echo "Doctrine: NO MERCY, NO DOUBTS"
echo "Version: 2.0.0"
echo "Dry Run: $DRY_RUN"
echo ""

# Enforcement block to add (after agent-spec: line in yaml block)
ENFORCEMENT_BLOCK='  # MANDATORY: NO MERCY, NO DOUBTS enforcement v2.0.0
  enforcement:
    doctrine: "no-mercy-no-doubts"
    version: "2.0.0"
    compliance: mandatory'

for agent_file in "$AGENTS_DIR"/*.agent.md; do
    filename=$(basename "$agent_file")

    # Skip if already has enforcement block with version 2.0.0
    if grep -q 'version: "2.0.0"' "$agent_file" 2>/dev/null && grep -q 'doctrine.*no-mercy-no-doubts' "$agent_file" 2>/dev/null; then
        echo "SKIP: $filename (already v2.0.0 compliant)"
        ((SKIPPED++))
        continue
    fi

    # Check if has agent-spec block
    if ! grep -q 'agent-spec:' "$agent_file" 2>/dev/null; then
        echo "WARN: $filename (no agent-spec block found)"
        ((FAILED++))
        continue
    fi

    # Check if already has any enforcement block (needs upgrade)
    if grep -q 'enforcement:' "$agent_file" 2>/dev/null; then
        echo "UPGRADE: $filename (upgrading to v2.0.0)"
        if [ "$DRY_RUN" = "false" ]; then
            # Replace old enforcement block with new one
            sed -i '' '/enforcement:/,/compliance: mandatory/c\
  # MANDATORY: NO MERCY, NO DOUBTS enforcement v2.0.0\
  enforcement:\
    doctrine: "no-mercy-no-doubts"\
    version: "2.0.0"\
    compliance: mandatory' "$agent_file" 2>/dev/null || true
        fi
        ((UPDATED++))
    else
        echo "ADD: $filename (adding enforcement block)"
        if [ "$DRY_RUN" = "false" ]; then
            # Add enforcement block after metadata section if present, otherwise after domains
            if grep -q 'metadata:' "$agent_file"; then
                # Insert before metadata:
                sed -i '' '/^  metadata:/i\
  # MANDATORY: NO MERCY, NO DOUBTS enforcement v2.0.0\
  enforcement:\
    doctrine: "no-mercy-no-doubts"\
    version: "2.0.0"\
    compliance: mandatory\
' "$agent_file" 2>/dev/null || true
            else
                # Insert before closing ``` of agent-spec
                awk '/```agent-spec yaml/,/```/{
                    if (/```$/ && NR>1) {
                        print "  # MANDATORY: NO MERCY, NO DOUBTS enforcement v2.0.0"
                        print "  enforcement:"
                        print "    doctrine: \"no-mercy-no-doubts\""
                        print "    version: \"2.0.0\""
                        print "    compliance: mandatory"
                        print ""
                    }
                }1' "$agent_file" > "${agent_file}.tmp" && mv "${agent_file}.tmp" "$agent_file" 2>/dev/null || true
            fi
        fi
        ((UPDATED++))
    fi
done

echo ""
echo "=== PROPAGATION SUMMARY ==="
echo "Updated: $UPDATED"
echo "Skipped: $SKIPPED"
echo "Failed: $FAILED"
echo "Total Agents: $((UPDATED + SKIPPED + FAILED))"
echo ""

if [ "$DRY_RUN" = "true" ]; then
    echo "DRY RUN COMPLETE - No changes made"
    echo "Run with DRY_RUN=false to apply changes"
else
    echo "PROPAGATION COMPLETE"
    echo "Execute '/nmnd-status' to verify compliance"
fi
