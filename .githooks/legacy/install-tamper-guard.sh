#!/usr/bin/env bash
set -euo pipefail
# =============================================================================
# AIAD SIX SIGMA PSYCHO MODE - Tamper Guard Installation
# =============================================================================
#
# This script installs the tamper guard pre-commit hook and initializes
# the contract digest for protected file verification.
#
# Usage:
#   ./scripts/hooks/install-tamper-guard.sh
#
# What it does:
#   1. Makes hooks executable
#   2. Configures git to use .githooks directory
#   3. Generates initial contract digest
#   4. Creates evidence log directory
#
# =============================================================================

set -e

# Colors
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
CYAN='\033[0;36m'
NC='\033[0m'

echo ""
echo -e "${CYAN}========================================${NC}"
echo -e "${CYAN}AIAD SIX SIGMA PSYCHO MODE${NC}"
echo -e "${CYAN}Tamper Guard Installation${NC}"
echo -e "${CYAN}========================================${NC}"
echo ""

# Get repository root
REPO_ROOT=$(git rev-parse --show-toplevel 2>/dev/null)
if [ -z "$REPO_ROOT" ]; then
    echo "ERROR: Not in a git repository"
    exit 1
fi

cd "$REPO_ROOT"

# Step 1: Make hooks executable
echo "Step 1: Making hooks executable..."
chmod +x .githooks/pre-commit-tamper-guard 2>/dev/null || true
chmod +x .githooks/pre-commit 2>/dev/null || true
chmod +x .githooks/pre-push 2>/dev/null || true
chmod +x .githooks/pre-commit-six-sigma 2>/dev/null || true
chmod +x .githooks/pre-push-six-sigma 2>/dev/null || true
echo -e "${GREEN}[OK]${NC} Hooks are executable"

# Step 2: Configure git hooks path
echo ""
echo "Step 2: Configuring git hooks path..."
git config core.hooksPath .githooks
echo -e "${GREEN}[OK]${NC} Git configured to use .githooks directory"

# Step 3: Create tamper guard directory
echo ""
echo "Step 3: Creating tamper guard directory..."
mkdir -p .aiad/tamper_guard
echo -e "${GREEN}[OK]${NC} Directory created: .aiad/tamper_guard"

# Step 4: Generate initial contract digest (if not exists)
echo ""
echo "Step 4: Checking contract digest..."
if [ -f ".aiad/tamper_guard/contract_digest.json" ]; then
    echo -e "${YELLOW}[SKIP]${NC} Contract digest already exists"
    echo "       Use 'mix aiad.tamper_guard --generate --force' to regenerate"
else
    if command -v mix &> /dev/null; then
        echo "Generating initial contract digest..."
        mix aiad.tamper_guard --generate 2>/dev/null || {
            echo -e "${YELLOW}[WARN]${NC} Could not generate digest (mix task may not be compiled)"
            echo "       Run 'mix compile && mix aiad.tamper_guard --generate' manually"
        }
    else
        echo -e "${YELLOW}[WARN]${NC} Mix not available, skipping digest generation"
        echo "       Run 'mix aiad.tamper_guard --generate' after compilation"
    fi
fi

# Step 5: Initialize evidence log
echo ""
echo "Step 5: Initializing evidence log..."
EVIDENCE_FILE=".aiad/tamper_guard/evidence.json"
if [ ! -f "$EVIDENCE_FILE" ]; then
    echo '{"version":"1.0.0","entries":[],"integrity_hash":null,"last_updated":null}' > "$EVIDENCE_FILE"
    echo -e "${GREEN}[OK]${NC} Evidence log initialized"
else
    echo -e "${YELLOW}[SKIP]${NC} Evidence log already exists"
fi

# Summary
echo ""
echo -e "${CYAN}========================================${NC}"
echo -e "${CYAN}Installation Complete${NC}"
echo -e "${CYAN}========================================${NC}"
echo ""
echo "Tamper Guard is now active!"
echo ""
echo "Protected paths:"
echo "  - .aiad/"
echo "  - .gitlab-ci.yml"
echo "  - scripts/hooks/"
echo "  - lib/mix/tasks/aiad.*"
echo "  - apps/prismatic/lib/prismatic/aiad/"
echo "  - .github/CODEOWNERS"
echo "  - apps/prismatic_safety/"
echo ""
echo "Commands:"
echo "  mix aiad.tamper_guard --verify    # Verify protected files"
echo "  mix aiad.tamper_guard --list      # List protected paths"
echo "  mix aiad.tamper_guard --evidence  # View audit log"
echo ""
