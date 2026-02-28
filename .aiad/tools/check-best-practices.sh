#!/bin/bash
# Check code against language-specific best practices
#
# Version: 1.0.0
# Last Updated: 2025-11-11
#
# Usage:
#   ./.aiad/tools/check-best-practices.sh [language]
#
# Examples:
#   ./.aiad/tools/check-best-practices.sh          # Check all languages
#   ./.aiad/tools/check-best-practices.sh elixir   # Check Elixir only
#
# Exit codes:
#   0 - All checks passed
#   1 - One or more checks failed

set -e

# Colors
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m'

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd "$SCRIPT_DIR/../.." && pwd)"
LANGUAGES_DIR="$SCRIPT_DIR/../languages"

LANGUAGE="${1:-all}"
VIOLATIONS=0

echo -e "${BLUE}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${NC}"
echo -e "${BLUE}AIAD Best Practices Checker${NC}"
echo -e "${BLUE}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${NC}"
echo ""
echo "Project: $PROJECT_ROOT"
echo "Language: $LANGUAGE"
echo ""

# Check Elixir
if [ "$LANGUAGE" = "all" ] || [ "$LANGUAGE" = "elixir" ]; then
  echo -e "${YELLOW}→ Checking Elixir best practices...${NC}"

  # Memory Safety (String.to_atom)
  echo "  Checking String.to_atom usage..."
  if find "$PROJECT_ROOT/apps" -name "*.ex" -exec grep -l "String\.to_atom(" {} \; | grep -v "/test/" | grep -q .; then
    echo -e "  ${RED}✗ Found String.to_atom in production code${NC}"
    find "$PROJECT_ROOT/apps" -name "*.ex" -exec grep -n "String\.to_atom(" {} + | grep -v "/test/" | head -5
    ((VIOLATIONS++))
  else
    echo -e "  ${GREEN}✓ No String.to_atom violations${NC}"
  fi

  # Timing Patterns (Process.sleep)
  echo "  Checking Process.sleep usage..."
  if find "$PROJECT_ROOT/apps" -name "*.ex" -path "*/lib/*" -exec grep -l "Process\.sleep\|:timer\.sleep" {} \; | grep -q .; then
    echo -e "  ${RED}✗ Found Process.sleep in lib/${NC}"
    find "$PROJECT_ROOT/apps" -name "*.ex" -path "*/lib/*" -exec grep -n "Process\.sleep\|:timer\.sleep" {} + | head -5
    ((VIOLATIONS++))
  else
    echo -e "  ${GREEN}✓ No Process.sleep violations${NC}"
  fi

  # Guard Functions
  echo "  Checking guard function violations..."
  if find "$PROJECT_ROOT/apps" -name "*.ex" -exec grep -l "when.*Decimal\.\|when.*MyModule\." {} \; | grep -q .; then
    echo -e "  ${YELLOW}⚠ Potential guard function violations${NC}"
    find "$PROJECT_ROOT/apps" -name "*.ex" -exec grep -n "when.*Decimal\.\|when.*MyModule\." {} + | head -5
  else
    echo -e "  ${GREEN}✓ No guard function violations${NC}"
  fi

  echo ""
fi

# Check Python
if [ "$LANGUAGE" = "all" ] || [ "$LANGUAGE" = "python" ]; then
  if find "$PROJECT_ROOT" -name "*.py" -not -path "*/venv/*" | grep -q .; then
    echo -e "${YELLOW}→ Checking Python best practices...${NC}"

    # Mutable Defaults
    echo "  Checking mutable default arguments..."
    if find "$PROJECT_ROOT" -name "*.py" -exec grep -l "def.*=\[\]\|def.*={}" {} \; | grep -q .; then
      echo -e "  ${RED}✗ Found mutable default arguments${NC}"
      find "$PROJECT_ROOT" -name "*.py" -exec grep -n "def.*=\[\]\|def.*={}" {} + | head -5
      ((VIOLATIONS++))
    else
      echo -e "  ${GREEN}✓ No mutable default violations${NC}"
    fi

    # Bare Except
    echo "  Checking bare except clauses..."
    if find "$PROJECT_ROOT" -name "*.py" -exec grep -l "except:" {} \; | grep -q .; then
      echo -e "  ${RED}✗ Found bare except clauses${NC}"
      find "$PROJECT_ROOT" -name "*.py" -exec grep -n "except:" {} + | head -5
      ((VIOLATIONS++))
    else
      echo -e "  ${GREEN}✓ No bare except violations${NC}"
    fi

    echo ""
  fi
fi

# Summary
echo -e "${BLUE}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${NC}"
echo -e "${BLUE}Summary${NC}"
echo -e "${BLUE}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${NC}"
echo ""

if [ $VIOLATIONS -eq 0 ]; then
  echo -e "${GREEN}✅ All best practices checks passed${NC}"
  exit 0
else
  echo -e "${RED}❌ Found $VIOLATIONS violation(s)${NC}"
  echo ""
  echo "See documentation:"
  echo "  - Elixir: $LANGUAGES_DIR/elixir/best-practices.md"
  echo "  - Python: $LANGUAGES_DIR/python/best-practices.md"
  exit 1
fi
