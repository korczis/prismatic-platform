#!/bin/bash
set -euo pipefail
# Full quality analysis (pre-commit / CI)
# Expected duration: 50-60 seconds

set -Eeuo pipefail

echo "🔍 FULL QUALITY ANALYSIS"
echo "=========================================="
echo ""

# 1. Format check
echo "1️⃣  Code formatting..."
mix format --check-formatted || {
  echo "❌ Format failed"
  exit 1
}
echo ""

# 2. Compilation (all environments)
echo "2️⃣  Compilation (dev/test/prod)..."
mix clean
mix deps.get
mix compile --warnings-as-errors --force
MIX_ENV=test mix compile --warnings-as-errors
MIX_ENV=prod mix compile --warnings-as-errors
echo ""

# 3. Full Credo analysis (strict mode)
echo "3️⃣  Credo analysis (strict)..."
time mix credo --strict
echo ""

# 4. Quality gates
echo "4️⃣  Quality gates..."
mix quality.gates
echo ""

# 5. Tests
echo "5️⃣  Test suite..."
mix test
echo ""

echo "=========================================="
echo "✅ FULL QUALITY ANALYSIS PASSED"
