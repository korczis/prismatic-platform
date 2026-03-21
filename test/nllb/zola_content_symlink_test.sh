#!/usr/bin/env bash
# NLLB Regression Test: Zola content symlink integrity
# Validates that the content symlink exists and Zola can see content pages.
# This test prevents regression of the 2026-03-21 glossary breakage where
# commit 1ca2ea79bb moved content without leaving a symlink for Zola.

set -euo pipefail

RED='\033[0;31m'
GREEN='\033[0;32m'
NC='\033[0m'

FAILURES=0

# Test 1: Symlink exists
if [[ -L "sites/promo/content" ]] || [[ -d "sites/promo/content" ]]; then
    echo -e "${GREEN}PASS${NC}: sites/promo/content exists"
else
    echo -e "${RED}FAIL${NC}: sites/promo/content missing"
    FAILURES=$((FAILURES + 1))
fi

# Test 2: Content resolves to real directory with files
CONTENT_COUNT=$(find -L sites/promo/content -name "*.md" -type f 2>/dev/null | wc -l | tr -d ' ')
if [[ "$CONTENT_COUNT" -gt 100 ]]; then
    echo -e "${GREEN}PASS${NC}: Content has $CONTENT_COUNT .md files (expected >100)"
else
    echo -e "${RED}FAIL${NC}: Content has only $CONTENT_COUNT .md files (expected >100)"
    FAILURES=$((FAILURES + 1))
fi

# Test 3: Glossary section exists with entries
GLOSSARY_COUNT=$(find -L sites/promo/content/glossary -name "*.md" -not -name "_index.md" -type f 2>/dev/null | wc -l | tr -d ' ')
if [[ "$GLOSSARY_COUNT" -gt 800 ]]; then
    echo -e "${GREEN}PASS${NC}: Glossary has $GLOSSARY_COUNT entries (expected >800)"
else
    echo -e "${RED}FAIL${NC}: Glossary has only $GLOSSARY_COUNT entries (expected >800)"
    FAILURES=$((FAILURES + 1))
fi

# Test 4: All sections have _index.md
MISSING=0
for dir in sites/promo/content/*/; do
    [[ ! -d "$dir" ]] && continue
    if [[ ! -f "$dir/_index.md" ]]; then
        echo -e "${RED}FAIL${NC}: Missing _index.md in $dir"
        MISSING=$((MISSING + 1))
    fi
done
if [[ "$MISSING" -eq 0 ]]; then
    echo -e "${GREEN}PASS${NC}: All sections have _index.md"
else
    FAILURES=$((FAILURES + MISSING))
fi

echo ""
if [[ $FAILURES -gt 0 ]]; then
    echo -e "${RED}FAILED: $FAILURES test(s) failed${NC}"
    exit 1
fi
echo -e "${GREEN}ALL TESTS PASSED${NC}"
exit 0
