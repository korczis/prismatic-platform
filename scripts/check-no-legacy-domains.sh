#!/usr/bin/env bash
set -euo pipefail

# Regression guard: prevent reintroduction of legacy prismatic-reality.com domain.
# This script is integrated into pre-push and CI gates to catch domain references
# that slip past code review.
#
# Usage:
#   scripts/check-no-legacy-domains.sh
#
# Exit codes:
#   0 = no legacy domain found (success)
#   1 = legacy domain found (failure)

if git grep -n 'prismatic-reality\.com' -- \
  ':(exclude)_build/**' \
  ':(exclude)deps/**' \
  ':(exclude)node_modules/**' \
  ':(exclude)assets/node_modules/**' \
  ':(exclude)coverage/**' \
  ':(exclude)tmp/**' \
  ':(exclude)playwright-report/**' \
  ':(exclude)test-results/**' \
  ':(exclude).git/**' \
  ':(exclude)scripts/check-no-legacy-domains.sh' \
  ':(exclude).claude/session-context/**' \
  ':(exclude).claude/archives/**'
then
  echo "❌ ERROR: legacy domain 'prismatic-reality.com' is still present."
  echo "Rerun domain replacement or remove manually."
  exit 1
fi

echo "✅ OK: no legacy 'prismatic-reality.com' references found."
exit 0
