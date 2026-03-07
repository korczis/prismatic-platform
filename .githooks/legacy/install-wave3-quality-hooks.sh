#!/bin/bash
set -euo pipefail
# ARCHER SUPREME: Wave 3 Quality Infrastructure Hook Installer
# Version: 3.0.0
#
# This script installs the enhanced quality protection hooks for Wave 3 infrastructure.

set -e

echo "========================================"
echo "ARCHER SUPREME: Wave 3 Hook Installation"
echo "========================================"

HOOKS_DIR="$(dirname "$0")"
GIT_HOOKS_DIR="$(git rev-parse --git-dir)/hooks"

# Backup existing pre-commit if it exists
if [ -f "$GIT_HOOKS_DIR/pre-commit" ]; then
    echo "Backing up existing pre-commit hook..."
    cp "$GIT_HOOKS_DIR/pre-commit" "$GIT_HOOKS_DIR/pre-commit.backup.$(date +%Y%m%d%H%M%S)"
fi

# Install new predictive quality hook
echo "Installing Wave 3 predictive quality pre-commit hook..."
cp "$HOOKS_DIR/pre-commit-predictive-quality" "$GIT_HOOKS_DIR/pre-commit"
chmod +x "$GIT_HOOKS_DIR/pre-commit"

echo ""
echo "Installation complete!"
echo ""
echo "Installed hooks:"
echo "  - pre-commit: Wave 3 Predictive Quality Gate"
echo ""
echo "Features enabled:"
echo "  - Predictive regression analysis"
echo "  - Quality ceiling enforcement (163 max)"
echo "  - Domain health quick checks"
echo "  - Trend-aware quality gating"
echo ""
echo "========================================"
echo "Quality infrastructure ready!"
echo "========================================"
