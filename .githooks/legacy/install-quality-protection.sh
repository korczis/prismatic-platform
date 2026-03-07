#!/bin/bash
set -euo pipefail

# Install Quality Protection Hook
# ARCHER SUPREME Extra Mile Infrastructure

set -e

echo "🛡️  Installing ARCHER SUPREME Quality Protection Hook"

# Make the quality protection hook executable
chmod +x .githooks/pre-commit-quality-protection

# Add to git hooks path
git config core.hooksPath .githooks

# Create symlink for the enhanced hook (optional - for gradual rollout)
if [[ ! -f .githooks/pre-commit-enhanced ]]; then
    ln -s pre-commit-quality-protection .githooks/pre-commit-enhanced
    echo "✅ Created enhanced pre-commit hook symlink"
fi

# Ensure jq is available (required for Quality DNA parsing)
if ! command -v jq &> /dev/null; then
    echo "⚠️  Warning: jq not found. Quality DNA parsing will be limited."
    echo "   Install jq with: brew install jq (macOS) or apt-get install jq (Linux)"
else
    echo "✅ jq found - Quality DNA parsing enabled"
fi

# Create quality predictions log directory
mkdir -p .claude/quality-dna
touch .claude/quality-dna/predictions.log

echo "🎯 Quality Protection Hook installed successfully"
echo ""
echo "Features enabled:"
echo "  • Predictive regression analysis"
echo "  • Quality DNA state checking"
echo "  • Emergency block enforcement"
echo "  • Pattern-based risk scoring"
echo ""
echo "To activate, use the enhanced hook:"
echo "  mv .githooks/pre-commit .githooks/pre-commit-original"
echo "  ln -s pre-commit-quality-protection .githooks/pre-commit"
echo ""
echo "Or test manually:"
echo "  ./.githooks/pre-commit-quality-protection"