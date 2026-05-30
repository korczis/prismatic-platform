#!/bin/bash
# =============================================================================
# PRISMATIC PLATFORM - RELEASE VALIDATION SCRIPT
# =============================================================================
# Comprehensive release artifact validation
# Checks structure, permissions, executables, and basic startup
#
# Usage: ./scripts/release-validate.sh [release-path]
# =============================================================================

set -eu

RELEASE_PATH="${1:-./_build/prod/rel/prismatic}"
RELEASE_VERSION="0.6.0"

# Color codes for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m' # No Color

# Test counters
PASSED=0
FAILED=0

# Helper functions
pass() {
  echo -e "${GREEN}✅${NC} $*"
  ((PASSED++))
}

fail() {
  echo -e "${RED}❌${NC} $*"
  ((FAILED++))
}

warn() {
  echo -e "${YELLOW}⚠️${NC} $*"
}

section() {
  echo ""
  echo "═══════════════════════════════════════════════════════════════════"
  echo "$*"
  echo "═══════════════════════════════════════════════════════════════════"
}

# =============================================================================
# VALIDATION CHECKS
# =============================================================================

section "RELEASE ARTIFACT VALIDATION"

# Check release directory exists
if [ -d "$RELEASE_PATH" ]; then
  pass "Release directory exists: $RELEASE_PATH"
else
  fail "Release directory not found: $RELEASE_PATH"
  exit 1
fi

# Check essential files exist
section "ESSENTIAL FILES"

files=(
  "bin/prismatic"
  "bin/migrate"
  "bin/status"
  "bin/health"
  "lib/prismatic-$RELEASE_VERSION"
  "releases/$RELEASE_VERSION/start"
  "releases/$RELEASE_VERSION/start_clean"
  "releases/$RELEASE_VERSION/start_iex"
  "releases/$RELEASE_VERSION/RELEASE.md"
)

for file in "${files[@]}"; do
  if [ -e "$RELEASE_PATH/$file" ]; then
    pass "Found: $file"
  else
    fail "Missing: $file"
  fi
done

# Check executable permissions
section "EXECUTABLE PERMISSIONS"

execs=(
  "bin/prismatic"
  "bin/migrate"
  "bin/status"
  "bin/health"
)

for exec in "${execs[@]}"; do
  if [ -x "$RELEASE_PATH/$exec" ]; then
    pass "Executable: $exec"
  else
    fail "Not executable: $exec (run: chmod +x)"
  fi
done

# Check BEAM files integrity
section "BEAM FILES INTEGRITY"

beam_count=$(find "$RELEASE_PATH/lib" -name "*.beam" 2>/dev/null | wc -l)
if [ $beam_count -gt 0 ]; then
  pass "Found $beam_count BEAM files"
else
  fail "No BEAM files found"
fi

# Check ERTS (Erlang Runtime System)
section "ERLANG RUNTIME SYSTEM"

erts_dir=$(find "$RELEASE_PATH" -maxdepth 1 -name "erts-*" -type d | head -1)
if [ -n "$erts_dir" ]; then
  erts_version=$(basename "$erts_dir")
  pass "ERTS included: $erts_version"

  if [ -x "$erts_dir/bin/erl" ]; then
    pass "ERTS erl executable found"
    "$erts_dir/bin/erl" -version 2>&1 | head -1 | sed 's/^/  /'
  else
    fail "ERTS erl executable not found or not executable"
  fi
else
  fail "ERTS directory not found"
fi

# Check configuration
section "CONFIGURATION"

if [ -f "$RELEASE_PATH/releases/$RELEASE_VERSION/runtime.exs" ]; then
  pass "Runtime configuration found"
else
  warn "Runtime configuration not found (may be loaded from environment)"
fi

# Check releases manifest
section "RELEASE MANIFEST"

if [ -f "$RELEASE_PATH/releases/$RELEASE_VERSION/MANIFEST.tar.gz" ]; then
  pass "Release manifest found"
  tar -tzf "$RELEASE_PATH/releases/$RELEASE_VERSION/MANIFEST.tar.gz" | head -5 | sed 's/^/  /'
else
  warn "Release manifest not found (may be optional)"
fi

# Calculate disk space
section "DISK SPACE"

size=$(du -sh "$RELEASE_PATH" 2>/dev/null | cut -f1)
echo "Release size: $size"

# Check for common issues
section "COMMON ISSUES CHECK"

# Check for hardcoded paths
if grep -r "^/opt\|^/home" "$RELEASE_PATH/lib" 2>/dev/null | grep -v ".so"; then
  fail "Found hardcoded absolute paths"
else
  pass "No hardcoded absolute paths detected"
fi

# Check for environment variables in compiled code
if grep -r "System.get_env" "$RELEASE_PATH/lib" 2>/dev/null | head -3; then
  warn "System.get_env calls found (expected if using runtime config)"
else
  pass "Code appears to use runtime configuration correctly"
fi

# =============================================================================
# STARTUP TEST
# =============================================================================

section "STARTUP TEST (DRY-RUN)"

# Create temporary test directory
TEST_DIR=$(mktemp -d)
trap "rm -rf $TEST_DIR" EXIT

# Extract release to test directory
cp -r "$RELEASE_PATH" "$TEST_DIR/prismatic"
cd "$TEST_DIR/prismatic"

# Test that erl can find beam files
if "$RELEASE_PATH/erts-"*/bin/erl -boot "$RELEASE_PATH/releases/$RELEASE_VERSION/start_clean" \
  -noinput -eval "halt(0)" 2>&1 | grep -q "Error\|error" 2>/dev/null; then
  fail "Startup test failed - check BEAM files"
else
  pass "Startup test passed (clean boot)"
fi

# =============================================================================
# SUMMARY
# =============================================================================

section "VALIDATION SUMMARY"

echo "Passed: $PASSED"
echo "Failed: $FAILED"

if [ $FAILED -eq 0 ]; then
  echo ""
  echo -e "${GREEN}✅ Release validation PASSED${NC}"
  echo ""
  echo "Next steps:"
  echo "  1. Set required environment variables (see DEPLOYMENT_GUIDE.md)"
  echo "  2. Run database migrations: bin/prismatic eval \"Prismatic.Release.migrate()\""
  echo "  3. Start application: bin/prismatic start"
  echo ""
  exit 0
else
  echo ""
  echo -e "${RED}❌ Release validation FAILED${NC}"
  echo ""
  echo "Fix issues above before deploying release."
  exit 1
fi
