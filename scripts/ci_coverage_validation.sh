#!/bin/bash
# CI/CD Coverage Validation Script
# NMND Doctrine: NO WAY BACK - Prevents deployment with coverage gaps

set -euo pipefail

echo "🚀 CI/CD Coverage Validation Starting..."
echo "⚡ Target: 100% coverage across all apps"

# Setup
mix deps.get
mix compile --warnings-as-errors

# Run comprehensive test suite
echo "📊 Running comprehensive test coverage..."

if ! mix test --cover --warnings-as-errors; then
  echo ""
  echo "❌ DEPLOYMENT BLOCKED: Coverage requirements not met"
  echo "🔥 NMND DOCTRINE: NO WAY BACK - All tests must pass with 100% coverage"
  echo ""
  echo "Coverage report:"
  mix coveralls.detail || true
  echo ""
  exit 1
fi

# Additional quality checks
echo "🎯 Running quality gates..."

mix format --check-formatted
mix credo --strict
mix dialyzer --halt-exit-status

echo "✅ All quality gates passed"
echo "🎉 Deployment approved - NMND compliance verified"
