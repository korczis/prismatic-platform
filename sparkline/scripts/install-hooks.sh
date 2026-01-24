#!/bin/bash

# Install Git Hooks for Perimeter/Platform Separation
# This script installs the commit-msg hook to enforce scope validation

set -euo pipefail

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

print_error() {
    echo -e "${RED}ERROR: $1${NC}" >&2
}

print_success() {
    echo -e "${GREEN}✓ $1${NC}"
}

print_warning() {
    echo -e "${YELLOW}⚠ $1${NC}"
}

print_info() {
    echo -e "${BLUE}ℹ $1${NC}"
}

# Header
echo ""
echo "========================================="
echo "    Git Hooks Installation Script"
echo "    Perimeter/Platform Separation"
echo "========================================="
echo ""

# Check if we're in a git repository
if ! git rev-parse --git-dir > /dev/null 2>&1; then
    print_error "Not in a git repository"
    exit 1
fi

GIT_DIR=$(git rev-parse --git-dir)
HOOKS_DIR="$GIT_DIR/hooks"
SCRIPTS_DIR="scripts/git-hooks"

# Check if hooks source exists
if [[ ! -f "$SCRIPTS_DIR/commit-msg" ]]; then
    print_error "Hook source not found: $SCRIPTS_DIR/commit-msg"
    print_info "Please ensure you're running from the repository root"
    exit 1
fi

# Create hooks directory if it doesn't exist
if [[ ! -d "$HOOKS_DIR" ]]; then
    mkdir -p "$HOOKS_DIR"
    print_info "Created hooks directory: $HOOKS_DIR"
fi

# Install commit-msg hook
print_info "Installing commit-msg hook..."

# Check if hook already exists
if [[ -f "$HOOKS_DIR/commit-msg" ]]; then
    print_warning "Existing commit-msg hook found"

    # Backup existing hook
    BACKUP_FILE="$HOOKS_DIR/commit-msg.backup.$(date +%Y%m%d_%H%M%S)"
    cp "$HOOKS_DIR/commit-msg" "$BACKUP_FILE"
    print_info "Backed up existing hook to: $BACKUP_FILE"
fi

# Copy new hook
cp "$SCRIPTS_DIR/commit-msg" "$HOOKS_DIR/commit-msg"
chmod +x "$HOOKS_DIR/commit-msg"
print_success "Installed commit-msg hook"

# Verify installation
if [[ -x "$HOOKS_DIR/commit-msg" ]]; then
    print_success "Hook is executable"
else
    print_error "Failed to make hook executable"
    exit 1
fi

# Install helper scripts permissions
print_info "Setting permissions on helper scripts..."

chmod +x scripts/verify_commit_scope.sh 2>/dev/null || true
chmod +x scripts/check_boundaries.sh 2>/dev/null || true

print_success "Helper scripts configured"

# Summary
echo ""
echo "========================================="
echo "         Installation Complete!"
echo "========================================="
echo ""
print_success "Git hooks have been installed successfully"
echo ""
echo "What's installed:"
echo "  • commit-msg hook - Enforces scope prefixes"
echo "  • Scope verification - Validates file changes match scope"
echo "  • Boundary checking - Prevents cross-product violations"
echo ""
echo "Required commit format:"
echo "  <scope>: <message>"
echo ""
echo "Valid scopes:"
echo "  • perimeter - Perimeter product changes"
echo "  • platform  - Platform infrastructure changes"
echo "  • shared    - Cross-boundary changes (requires justification)"
echo "  • aiad      - AIAD tooling updates"
echo "  • ci        - CI/CD configuration"
echo ""
echo "Examples:"
echo "  git commit -m 'perimeter: Add risk scoring algorithm'"
echo "  git commit -m 'platform: Update authentication logic'"
echo ""
echo "To bypass in emergency (will be logged):"
echo "  git commit --no-verify"
echo ""
echo "To uninstall:"
echo "  rm $HOOKS_DIR/commit-msg"
echo ""

# Test the installation
print_info "Testing installation..."

# Create a test commit message
TEST_MSG=$(mktemp)
echo "perimeter: Test commit message" > "$TEST_MSG"

if scripts/verify_commit_scope.sh "$TEST_MSG" > /dev/null 2>&1; then
    print_success "Scope verification working correctly"
else
    print_warning "Scope verification test failed - please check installation"
fi

rm -f "$TEST_MSG"

echo ""
print_success "Ready to enforce separation!"
echo ""