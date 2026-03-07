#!/bin/bash
set -euo pipefail
# Quick quality checks for development (< 5 seconds)
# Full Credo analysis runs only in CI/pre-commit

set -Eeuo pipefail

echo "⚡ QUICK QUALITY CHECK (Development Mode)"
echo "=========================================="
echo ""

# 1. Format check (FAST - <1 second)
echo "1️⃣  Checking code formatting..."
time mix format --check-formatted || {
  echo "❌ Code not formatted. Run: mix format"
  exit 1
}
echo "✅ Code formatting OK"
echo ""

# 2. Compilation with warnings-as-errors (FAST - ~5-10 seconds with cache)
echo "2️⃣  Compiling with zero-warning policy..."
time mix compile --warnings-as-errors --force || {
  echo "❌ Compilation warnings detected"
  exit 1
}
echo "✅ Compilation OK"
echo ""

# 3. P0 critical checks only (custom fast checks)
echo "3️⃣  Running P0 critical checks..."
time mix quality.memory_safety || {
  echo "⚠️  Memory safety violations detected (non-blocking)"
}
echo "✅ P0 checks complete"
echo ""

echo "=========================================="
echo "✅ QUICK QUALITY CHECK PASSED"
echo ""
echo "💡 For full analysis, run:"
echo "   - Pre-commit:  git commit (auto-triggers full Credo)"
echo "   - Manual:      mix credo --strict"
echo "   - CI:          Automatic on push"
