#!/bin/bash

# Test script for VISION_NO_MOCK strict mode
# Usage: ./test_strict_mode.sh

set -e

echo "=== Sparkline Vision Strict Mode Test Suite ==="
echo

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m' # No Color

# Test 1: Strict mode with no API keys (should fail)
echo -e "${YELLOW}Test 1: Strict mode with no API keys${NC}"
echo "Setting VISION_NO_MOCK=1 and removing API keys..."

VISION_NO_MOCK=1 \
  ANTHROPIC_API_KEY="" \
  OPENAI_API_KEY="" \
  mix test test/sparkline/vision/provider_resolver_strict_mode_test.exs:24 --no-start || {
    echo -e "${GREEN}✓ Test correctly failed as expected${NC}"
  }

echo

# Test 2: Non-strict mode with no API keys (should use mock)
echo -e "${YELLOW}Test 2: Non-strict mode allows mock fallback${NC}"
echo "Unsetting VISION_NO_MOCK..."

VISION_NO_MOCK="" \
  ANTHROPIC_API_KEY="" \
  OPENAI_API_KEY="" \
  mix test test/sparkline/vision/provider_resolver_strict_mode_test.exs:102 --no-start && {
    echo -e "${GREEN}✓ Test passed - mock fallback works${NC}"
  } || {
    echo -e "${RED}✗ Test failed unexpectedly${NC}"
    exit 1
  }

echo

# Test 3: Run all strict mode unit tests
echo -e "${YELLOW}Test 3: Running all provider resolver strict mode tests${NC}"

mix test test/sparkline/vision/provider_resolver_strict_mode_test.exs && {
  echo -e "${GREEN}✓ All provider resolver tests passed${NC}"
} || {
  echo -e "${RED}✗ Provider resolver tests failed${NC}"
  exit 1
}

echo

# Test 4: Integration tests
echo -e "${YELLOW}Test 4: Running strict mode integration tests${NC}"

mix test test/sparkline/vision/strict_mode_integration_test.exs --exclude expensive && {
  echo -e "${GREEN}✓ Integration tests passed${NC}"
} || {
  echo -e "${RED}✗ Integration tests failed${NC}"
  exit 1
}

echo

# Test 5: Controller error handling
echo -e "${YELLOW}Test 5: Running controller strict mode tests${NC}"

mix test test/sparkline_web/controllers/sparkline_analyze_strict_mode_test.exs && {
  echo -e "${GREEN}✓ Controller tests passed${NC}"
} || {
  echo -e "${RED}✗ Controller tests failed${NC}"
  exit 1
}

echo

# Test 6: Expensive test with real API (optional)
if [ -n "$ANTHROPIC_API_KEY" ]; then
  echo -e "${YELLOW}Test 6: Running expensive test with real Anthropic API${NC}"
  echo "ANTHROPIC_API_KEY is set, running real API test..."

  VISION_NO_MOCK=1 \
    mix test test/sparkline/vision/strict_mode_integration_test.exs --only expensive && {
      echo -e "${GREEN}✓ Real API test passed${NC}"
    } || {
      echo -e "${RED}✗ Real API test failed${NC}"
      exit 1
    }
else
  echo -e "${YELLOW}Test 6: Skipping expensive test (no ANTHROPIC_API_KEY)${NC}"
  echo "Set ANTHROPIC_API_KEY to run real API tests"
fi

echo
echo -e "${GREEN}=== All strict mode tests completed ===${NC}"
echo
echo "Environment variable usage:"
echo "  VISION_NO_MOCK=1        - Enable strict mode (no mock fallback)"
echo "  VISION_PROVIDER=<name>  - Force specific provider (anthropic/openai)"
echo "  ANTHROPIC_API_KEY=<key> - Anthropic API key for real vision"
echo "  OPENAI_API_KEY=<key>    - OpenAI API key for real vision"
echo
echo "Examples:"
echo "  # Strict mode with Anthropic"
echo "  VISION_NO_MOCK=1 ANTHROPIC_API_KEY=sk-ant-... mix phx.server"
echo
echo "  # Force failure in dev to test error handling"
echo "  VISION_NO_MOCK=1 iex -S mix phx.server"