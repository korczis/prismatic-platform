#!/bin/bash
# Setup script for Prismatic Platform quality gates
# ARCHER SUPREME Mission - Phase 5: CI/CD Pipeline Hardening

set -e

echo "🔧 Setting up quality gates pre-commit hook..."
echo ""

# Check if .git directory exists
if [ ! -d ".git" ]; then
  echo "❌ Error: Not a git repository"
  echo "Run this script from the project root directory"
  exit 1
fi

# Copy pre-commit hook to .git/hooks/
if [ -f ".githooks/pre-commit" ]; then
  echo "📋 Copying pre-commit hook to .git/hooks/"
  cp .githooks/pre-commit .git/hooks/pre-commit
  chmod +x .git/hooks/pre-commit
  echo "   ✅ Pre-commit hook installed"
else
  echo "❌ Error: .githooks/pre-commit not found"
  exit 1
fi

echo ""
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
echo "✅ Quality gates setup complete!"
echo ""
echo "Pre-commit hook will now check:"
echo "  1️⃣  Memory safety (String.to_atom violations)"
echo "  2️⃣  Timing patterns (Process.sleep in lib/)"
echo "  3️⃣  TODO format (must have ticket references)"
echo "  4️⃣  Compilation (zero warnings enforced)"
echo "  5️⃣  Code formatting (warning only)"
echo ""
echo "To bypass hook (not recommended): git commit --no-verify"
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
