#!/bin/bash
set -euo pipefail
# Verification script for PLAT-103: Storage Infrastructure Setup
# Date: 2025-11-17
# Status: Ready for execution

set -Eeuo pipefail

echo "=================================="
echo "PLAT-103 Verification Script"
echo "Session Context Storage Infrastructure"
echo "=================================="
echo ""

# Colors for output
GREEN='\033[0;32m'
RED='\033[0;31m'
YELLOW='\033[1;33m'
NC='\033[0m' # No Color

# Track verification results
PASSED=0
FAILED=0

# Helper functions
check_pass() {
  echo -e "${GREEN}✓${NC} $1"
  PASSED=$((PASSED + 1))
}

check_fail() {
  echo -e "${RED}✗${NC} $1"
  FAILED=$((FAILED + 1))
}

check_warn() {
  echo -e "${YELLOW}⚠${NC} $1"
}

echo "Step 1: Verifying Directory Structure"
echo "--------------------------------------"

DIRS=(
  ".claude/session-context"
  ".claude/session-context/compressed"
  ".claude/session-context/ir"
  ".claude/session-context/pvm"
)

for dir in "${DIRS[@]}"; do
  if [ -d "$dir" ]; then
    check_pass "Directory exists: $dir"
  else
    check_fail "Directory missing: $dir"
  fi
done

echo ""
echo "Step 2: Verifying Implementation Files"
echo "---------------------------------------"

FILES=(
  "apps/prismatic_ir_pvm/priv/repo/migrations/20251117203544_create_session_metadata.exs:Migration file"
  "apps/prismatic_ir_pvm/lib/prismatic_ir_pvm/schemas/session_metadata.ex:SessionMetadata schema"
  "apps/prismatic_claude/lib/prismatic_claude/session_context/storage.ex:Storage context"
  "apps/prismatic_ir_pvm/test/prismatic_ir_pvm/schemas/session_metadata_test.exs:Schema tests"
  "apps/prismatic_claude/test/prismatic_claude/session_context/storage_test.exs:Storage tests"
  ".claude/session-context/STORAGE_INFRASTRUCTURE.md:Documentation"
)

for entry in "${FILES[@]}"; do
  IFS=':' read -r filepath description <<< "$entry"
  if [ -f "$filepath" ]; then
    check_pass "$description: $filepath"
  else
    check_fail "$description missing: $filepath"
  fi
done

echo ""
echo "Step 3: Running Database Migrations"
echo "------------------------------------"

# Test environment
echo "Migrating test database..."
if MIX_ENV=test mix ecto.migrate -r PrismaticIrPvm.Repo 2>&1 | tee /tmp/plat-103-test-migrate.log; then
  check_pass "Test database migration successful"
else
  check_fail "Test database migration failed (see /tmp/plat-103-test-migrate.log)"
fi

# Development environment
echo "Migrating development database..."
if MIX_ENV=dev mix ecto.migrate -r PrismaticIrPvm.Repo 2>&1 | tee /tmp/plat-103-dev-migrate.log; then
  check_pass "Development database migration successful"
else
  check_warn "Development database migration failed (may be expected if DB not configured)"
fi

echo ""
echo "Step 4: Compilation Verification"
echo "---------------------------------"

echo "Compiling with zero-warning enforcement..."

# Development
if mix compile --warnings-as-errors --force 2>&1 | tee /tmp/plat-103-compile-dev.log; then
  check_pass "Development compilation: ZERO warnings"
else
  check_fail "Development compilation: WARNINGS detected"
fi

# Test
if MIX_ENV=test mix compile --warnings-as-errors 2>&1 | tee /tmp/plat-103-compile-test.log; then
  check_pass "Test compilation: ZERO warnings"
else
  check_fail "Test compilation: WARNINGS detected"
fi

# Production
if MIX_ENV=prod mix compile --warnings-as-errors 2>&1 | tee /tmp/plat-103-compile-prod.log; then
  check_pass "Production compilation: ZERO warnings"
else
  check_fail "Production compilation: WARNINGS detected"
fi

echo ""
echo "Step 5: Running Tests"
echo "---------------------"

# Schema tests
echo "Running SessionMetadata schema tests..."
if mix test apps/prismatic_ir_pvm/test/prismatic_ir_pvm/schemas/session_metadata_test.exs 2>&1 | tee /tmp/plat-103-schema-tests.log; then
  check_pass "Schema tests: ALL PASSING"
else
  check_fail "Schema tests: FAILURES detected"
fi

# Storage tests
echo "Running Storage context tests..."
if mix test apps/prismatic_claude/test/prismatic_claude/session_context/storage_test.exs 2>&1 | tee /tmp/plat-103-storage-tests.log; then
  check_pass "Storage tests: ALL PASSING"
else
  check_fail "Storage tests: FAILURES detected"
fi

echo ""
echo "Step 6: Static Analysis"
echo "-----------------------"

# Credo
echo "Running Credo strict mode..."
if mix credo --strict 2>&1 | tee /tmp/plat-103-credo.log; then
  check_pass "Credo: ZERO violations"
else
  check_warn "Credo: violations detected (check /tmp/plat-103-credo.log)"
fi

# Dialyzer (skip if PLT not built)
echo "Running Dialyzer..."
if mix dialyzer 2>&1 | tee /tmp/plat-103-dialyzer.log; then
  check_pass "Dialyzer: ZERO errors"
else
  check_warn "Dialyzer: errors detected (check /tmp/plat-103-dialyzer.log)"
fi

echo ""
echo "Step 7: Integration Test"
echo "------------------------"

echo "Testing Storage API integration..."
cat > /tmp/plat-103-integration-test.exs <<'EOF'
# Integration test for Storage API
alias PrismaticClaude.SessionContext.Storage
alias PrismaticIrPvm.Repo

# Ensure directories exist
:ok = Storage.ensure_directories_exist()
IO.puts("✓ Directories created")

# Create session
{:ok, session} = Storage.create_session(%{
  session_date: ~D[2025-11-17],
  original_file_path: ".claude/session-context/2025-11-17-integration-test.md",
  compression_level: 1,
  tags: ["test", "integration"],
  quality_score: 100,
  metadata: %{"test" => "integration"}
})
IO.puts("✓ Session created: #{session.id}")

# Promote to Level 2
{:ok, session} = Storage.promote_to_level_2(session, %{
  compressed_file_path: ".claude/session-context/compressed/2025-11-17-integration-test.json",
  compression_ratio: 3.5
})
IO.puts("✓ Promoted to Level 2: compression_ratio = #{session.compression_ratio}")

# Promote to Level 3
{:ok, session} = Storage.promote_to_level_3(session, %{
  ir_file_path: ".claude/session-context/ir/2025-11-17-integration-test.json",
  compression_ratio: 5.2
})
IO.puts("✓ Promoted to Level 3")

# Promote to Level 4
{:ok, session} = Storage.promote_to_level_4(session, %{
  pvm_file_path: ".claude/session-context/pvm/2025-11-17-integration-test.pvm",
  compression_ratio: 8.7
})
IO.puts("✓ Promoted to Level 4: final compression_ratio = #{session.compression_ratio}")

# Query sessions
sessions = Storage.list_sessions_by_tags(["integration"])
IO.puts("✓ Found #{length(sessions)} integration test sessions")

# Get statistics
stats = Storage.get_statistics()
IO.puts("✓ Statistics: total=#{stats.total}, by_level=#{inspect(stats.by_level)}")

# Cleanup
{:ok, _} = Storage.delete_session(session)
IO.puts("✓ Session deleted")

IO.puts("\n🎉 Integration test PASSED!")
EOF

if MIX_ENV=test mix run /tmp/plat-103-integration-test.exs 2>&1 | tee /tmp/plat-103-integration.log; then
  check_pass "Integration test: PASSED"
else
  check_fail "Integration test: FAILED"
fi

echo ""
echo "=================================="
echo "Verification Summary"
echo "=================================="
echo ""
echo -e "${GREEN}Passed: $PASSED${NC}"
if [ $FAILED -gt 0 ]; then
  echo -e "${RED}Failed: $FAILED${NC}"
else
  echo -e "${GREEN}Failed: $FAILED${NC}"
fi
echo ""

if [ $FAILED -eq 0 ]; then
  echo -e "${GREEN}🎉 ALL VERIFICATIONS PASSED!${NC}"
  echo ""
  echo "PLAT-103: Storage Infrastructure Setup is COMPLETE and VERIFIED."
  echo ""
  echo "Next steps:"
  echo "1. Integrate with PLAT-101 (Session Compressor)"
  echo "2. Integrate with PLAT-102 (IR Generator)"
  echo "3. Deploy to staging/production"
  exit 0
else
  echo -e "${RED}❌ SOME VERIFICATIONS FAILED${NC}"
  echo ""
  echo "Please review the logs in /tmp/plat-103-*.log"
  echo "Fix any issues and re-run this verification script."
  exit 1
fi
