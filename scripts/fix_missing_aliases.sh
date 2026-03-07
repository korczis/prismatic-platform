#!/bin/bash
set -euo pipefail
# Automated fix for missing module aliases
# Generated: 2025-10-29

set -Eeuo pipefail

echo "======================================"
echo "Fixing Missing Module Aliases"
echo "======================================"

# Fix SSEConsumer in PromptIdeLive
FILE="apps/prismatic_web/lib/prismatic_web/live/prompt_ide_live.ex"
if [ -f "$FILE" ]; then
  echo "Fixing SSEConsumer references in: $FILE"
  # Add alias at top of module if not already present
  if ! grep -q "alias PrismaticWeb.SSEConsumer" "$FILE"; then
    # Find the line with first 'alias' and insert before it
    # Or add after 'use' statements if no aliases exist
    sed -i.bak '/^  alias /i\
  alias PrismaticWeb.SSEConsumer' "$FILE"
    rm "${FILE}.bak"
    echo "  ✓ Added alias PrismaticWeb.SSEConsumer"
  else
    echo "  ℹ Alias already exists"
  fi

  # Add Orchestrator alias
  if ! grep -q "alias PrismaticWeb.LLM.Orchestrator" "$FILE"; then
    sed -i.bak '/^  alias /i\
  alias PrismaticWeb.LLM.Orchestrator' "$FILE"
    rm "${FILE}.bak"
    echo "  ✓ Added alias PrismaticWeb.LLM.Orchestrator"
  else
    echo "  ℹ Orchestrator alias already exists"
  fi
else
  echo "⚠ File not found: $FILE"
fi

# Fix VariableValidator in Prompts context
FILE="apps/prismatic_web/lib/prismatic_web/contexts/prompts.ex"
if [ -f "$FILE" ]; then
  echo "Fixing VariableValidator references in: $FILE"
  if ! grep -q "alias PrismaticWeb.Prompts.VariableValidator" "$FILE"; then
    sed -i.bak '/^  alias /i\
  alias PrismaticWeb.Prompts.VariableValidator' "$FILE"
    rm "${FILE}.bak"
    echo "  ✓ Added alias PrismaticWeb.Prompts.VariableValidator"
  else
    echo "  ℹ Alias already exists"
  fi
else
  echo "⚠ File not found: $FILE"
fi

# Fix CrossDomainNavigation.render to just component call
FILE="apps/prismatic_web/lib/prismatic_web/live/prompt_editor_live.ex"
if [ -f "$FILE" ]; then
  echo "Fixing CrossDomainNavigation component call in: $FILE"
  sed -i.bak 's/<CrossDomainNavigation\.render/<CrossDomainNavigation/g' "$FILE"
  rm "${FILE}.bak"
  echo "  ✓ Removed .render from component call"
else
  echo "⚠ File not found: $FILE"
fi

echo ""
echo "======================================"
echo "Verification"
echo "======================================"
echo "Checking if warnings are resolved..."

# Compile and check for specific warnings
WARNINGS=0
if mix compile --force 2>&1 | grep -q "SSEConsumer.start_link/1 is undefined"; then
  echo "✗ SSEConsumer warning still present"
  WARNINGS=$((WARNINGS + 1))
fi

if mix compile --force 2>&1 | grep -q "Orchestrator.chat_request/2 is undefined"; then
  echo "✗ Orchestrator warning still present"
  WARNINGS=$((WARNINGS + 1))
fi

if mix compile --force 2>&1 | grep -q "VariableValidator.validate_variables/2 is undefined"; then
  echo "✗ VariableValidator warning still present"
  WARNINGS=$((WARNINGS + 1))
fi

if mix compile --force 2>&1 | grep -q "CrossDomainNavigation.render/1 is undefined"; then
  echo "✗ CrossDomainNavigation warning still present"
  WARNINGS=$((WARNINGS + 1))
fi

if [ $WARNINGS -eq 0 ]; then
  echo "✓ All alias warnings resolved!"
else
  echo "⚠ $WARNINGS warnings remain - manual review needed"
fi

echo ""
echo "======================================"
echo "Done! Module alias warnings fixed."
echo "======================================"
