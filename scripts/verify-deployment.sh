#!/bin/bash
set -euo pipefail

# ARCHER SUPREME Deployment Verification Wrapper Script
#
# Quick wrapper for the comprehensive deployment verification script
#
# Usage:
#   ./scripts/verify-deployment.sh              # Run all verifications
#   ./scripts/verify-deployment.sh --fast       # Skip performance tests
#   ./scripts/verify-deployment.sh --production # Test against production

set -Eeuo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" &> /dev/null && pwd)"
PROJECT_DIR="$(dirname "$SCRIPT_DIR")"

echo "🚀 ARCHER SUPREME DEPLOYMENT VERIFICATION"
echo "Project: $PROJECT_DIR"
echo "=========================================="

cd "$PROJECT_DIR"

# Parse arguments
ARGS=()
if [[ "$*" == *"--fast"* ]]; then
    ARGS+=(--skip-performance)
fi

if [[ "$*" == *"--production"* ]]; then
    ARGS+=(--environment production)
fi

if [[ "$*" == *"--verbose"* ]] || [[ "$*" == *"-v"* ]]; then
    ARGS+=(--verbose)
fi

# Ensure we're in the right directory and have dependencies
echo "📦 Checking environment..."
mix deps.get > /dev/null 2>&1 || {
    echo "❌ Failed to get dependencies"
    exit 1
}

# Run the verification
echo "🔍 Running deployment verification..."
./scripts/deployment-verification.exs "${ARGS[@]}"

exit_code=$?

if [ $exit_code -eq 0 ]; then
    echo ""
    echo "🎯 ARCHER SUPREME VERIFICATION: SUCCESS"
    echo "✅ All verification steps passed"
    echo "📋 Check /tmp/ for detailed verification report"
else
    echo ""
    echo "❌ ARCHER SUPREME VERIFICATION: FAILED"
    echo "⚠️  Some verification steps failed"
    echo "📋 Check /tmp/ for detailed verification report"
    exit 1
fi