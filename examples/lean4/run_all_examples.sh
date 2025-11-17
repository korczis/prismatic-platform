#!/bin/bash
# Run all Lean4 adapter examples in sequence
#
# This script runs all 5 examples and reports success/failure for each.
# Useful for verifying examples after changes or for demonstration purposes.

set -e

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
cd "$SCRIPT_DIR"

echo "======================================================================"
echo "Running All Lean4 Adapter Examples"
echo "======================================================================"
echo ""

# Colors for output
GREEN='\033[0;32m'
RED='\033[0;31m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# Track results
total=0
passed=0
failed=0

# Function to run example
run_example() {
  local example=$1
  local name=$2

  total=$((total + 1))

  echo -e "${BLUE}Running: $name${NC}"
  echo "File: $example"
  echo ""

  if elixir "$example"; then
    echo -e "${GREEN}✓ PASSED${NC}"
    passed=$((passed + 1))
  else
    echo -e "${RED}✗ FAILED${NC}"
    failed=$((failed + 1))
  fi

  echo ""
  echo "----------------------------------------------------------------------"
  echo ""
}

# Run all examples
run_example "01_basic_reflexivity.exs" "Example 01: Basic Reflexivity"
run_example "02_axiom_based_proof.exs" "Example 02: Axiom-Based Proofs"
run_example "03_multi_argument_theorem.exs" "Example 03: Multi-Argument Theorems"
run_example "04_proof_strategies.exs" "Example 04: Proof Strategies"
run_example "05_integration_workflow.exs" "Example 05: Integration Workflow"

# Summary
echo "======================================================================"
echo "Summary"
echo "======================================================================"
echo ""
echo "Total Examples: $total"
echo -e "${GREEN}Passed: $passed${NC}"
echo -e "${RED}Failed: $failed${NC}"
echo ""

if [ $failed -eq 0 ]; then
  echo -e "${GREEN}All examples passed! 🎉${NC}"
  exit 0
else
  echo -e "${RED}Some examples failed. Check output above for details.${NC}"
  exit 1
fi
