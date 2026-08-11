#!/usr/bin/env bash

# Simple test for DX Flight Deck
set -euo pipefail

echo "=== DX Flight Deck Simple Tests ==="

# Test 1: Script exists and is executable
echo -n "Test 1: Script exists... "
if [[ -f "scripts/dx-flight.sh" && -x "scripts/dx-flight.sh" ]]; then
  echo "PASS"
else
  echo "FAIL"
  exit 1
fi

# Test 2: Help works
echo -n "Test 2: Help functionality... "
if ./scripts/dx-flight.sh --help >/dev/null 2>&1; then
  echo "PASS"
else
  echo "FAIL"
  exit 1
fi

# Test 3: Dry run works
echo -n "Test 3: Dry run mode... "
if ./scripts/dx-flight.sh /test --dry-run >/dev/null 2>&1; then
  echo "PASS"
else
  echo "FAIL"
  exit 1
fi

# Test 4: Prompt only works
echo -n "Test 4: Prompt only mode... "
if output=$(./scripts/dx-flight.sh /test --prompt-only --force-bypass 2>/dev/null) && [[ $output == *"Claude Code Prompt"* ]]; then
  echo "PASS"
else
  echo "FAIL"
  exit 1
fi

# Test 5: Just commands work
echo -n "Test 5: Just dx-flight help... "
if just dx-flight --help >/dev/null 2>&1; then
  echo "PASS"
else
  echo "FAIL"
  exit 1
fi

echo ""
echo "All tests passed! ✅"