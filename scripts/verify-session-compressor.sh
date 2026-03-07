#!/usr/bin/env bash
set -euo pipefail
#
# Verification script for PLAT-101: Session Compressor
#
# This script verifies the Session Compressor implementation:
# - Compilation (all environments)
# - Tests (comprehensive suite)
# - Quality gates (Credo, Dialyzer)
# - Integration testing
#
# Usage:
#   ./scripts/verify-session-compressor.sh
#

set -Eeuo pipefail

# Colors
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m' # No Color

# Track results
ERRORS=0

# Helper functions
print_step() {
  echo -e "${YELLOW}▶ $1${NC}"
}

print_success() {
  echo -e "${GREEN}✅ $1${NC}"
}

print_error() {
  echo -e "${RED}❌ $1${NC}"
  ((ERRORS++))
}

# Navigate to project root
cd "$(dirname "$0")/.."

echo "======================================"
echo "Session Compressor Verification"
echo "PLAT-101 Implementation"
echo "======================================"
echo ""

# Step 1: Check files exist
print_step "Checking implementation files..."

FILES=(
  "apps/prismatic_claude/lib/prismatic_claude/session_context/compressor.ex"
  "apps/prismatic_claude/lib/prismatic_claude/session_context/compressor/parser.ex"
  "apps/prismatic_claude/lib/prismatic_claude/session_context/compressor/extractor.ex"
  "apps/prismatic_claude/lib/prismatic_claude/session_context/compressor/summarizer.ex"
  "apps/prismatic_claude/lib/prismatic_claude/session_context/compressor/formatter.ex"
  "apps/prismatic_claude/test/prismatic_claude/session_context/compressor_test.exs"
)

for file in "${FILES[@]}"; do
  if [ -f "$file" ]; then
    print_success "Found: $file"
  else
    print_error "Missing: $file"
  fi
done

echo ""

# Step 2: Compilation
print_step "Compiling in dev environment..."
if mix compile --warnings-as-errors --force; then
  print_success "Dev compilation passed"
else
  print_error "Dev compilation failed"
fi

echo ""

print_step "Compiling in test environment..."
if MIX_ENV=test mix compile --warnings-as-errors; then
  print_success "Test compilation passed"
else
  print_error "Test compilation failed"
fi

echo ""

print_step "Compiling in prod environment..."
if MIX_ENV=prod mix compile --warnings-as-errors; then
  print_success "Prod compilation passed"
else
  print_error "Prod compilation failed"
fi

echo ""

# Step 3: Tests
print_step "Running tests..."
if mix test apps/prismatic_claude/test/prismatic_claude/session_context/compressor_test.exs; then
  print_success "All tests passed"
else
  print_error "Tests failed"
fi

echo ""

# Step 4: Test coverage
print_step "Checking test coverage..."
if mix test --cover apps/prismatic_claude/test/prismatic_claude/session_context/compressor_test.exs; then
  print_success "Test coverage check passed"
else
  print_error "Test coverage check failed"
fi

echo ""

# Step 5: Credo
print_step "Running Credo (strict mode)..."
if mix credo apps/prismatic_claude/lib/prismatic_claude/session_context/ --strict; then
  print_success "Credo passed (zero violations)"
else
  print_error "Credo found violations"
fi

echo ""

# Step 6: Dialyzer
print_step "Running Dialyzer (typespec verification)..."
if mix dialyzer apps/prismatic_claude/lib/prismatic_claude/session_context/; then
  print_success "Dialyzer passed (typespecs valid)"
else
  print_error "Dialyzer found issues"
fi

echo ""

# Step 7: Integration test
print_step "Running integration test..."

cat > /tmp/test_compressor.exs << 'EOF'
# Integration test for Session Compressor

# Read a real session file
session_file = ".claude/session-context/2025-11-17-plat-101-session-compressor-session.md"

unless File.exists?(session_file) do
  IO.puts("❌ Session file not found: #{session_file}")
  System.halt(1)
end

session_md = File.read!(session_file)
IO.puts("📄 Read session file: #{byte_size(session_md)} bytes")

# Compress
{:ok, compressed, metadata} = PrismaticClaude.SessionContext.Compressor.compress(session_md)

IO.puts("✅ Compression successful!")
IO.puts("   Original size: #{metadata.original_size} bytes")
IO.puts("   Compressed size: #{metadata.compressed_size} bytes")
IO.puts("   Compression ratio: #{metadata.compression_ratio}:1")
IO.puts("   Decisions preserved: #{metadata.decisions_count}")
IO.puts("   Files preserved: #{metadata.files_count}")
IO.puts("   Tickets preserved: #{metadata.tickets_count}")
IO.puts("   Latency: #{metadata.latency_ms}ms")

# Validate
case PrismaticClaude.SessionContext.Compressor.validate_preservation(session_md, compressed, metadata) do
  :ok ->
    IO.puts("✅ Validation passed - all critical facts preserved!")

    # Save compressed version
    output_file = ".claude/session-context/2025-11-17-plat-101-session-compressor-session-compressed.md"
    File.write!(output_file, compressed)
    IO.puts("💾 Saved compressed version: #{output_file}")

    System.halt(0)

  {:error, reason} ->
    IO.puts("❌ Validation failed: #{inspect(reason)}")
    System.halt(1)
end
EOF

if mix run /tmp/test_compressor.exs; then
  print_success "Integration test passed"
else
  print_error "Integration test failed"
fi

echo ""

# Step 8: Documentation check
print_step "Checking documentation..."
if mix docs; then
  print_success "Documentation generated successfully"
else
  print_error "Documentation generation failed"
fi

echo ""

# Summary
echo "======================================"
if [ $ERRORS -eq 0 ]; then
  echo -e "${GREEN}✅ ALL VERIFICATIONS PASSED${NC}"
  echo ""
  echo "Session Compressor (PLAT-101) is ready for:"
  echo "  ✅ Production use"
  echo "  ✅ CLI integration (Phase 2)"
  echo "  ✅ Automation (Phase 3)"
  echo ""
  exit 0
else
  echo -e "${RED}❌ $ERRORS VERIFICATION(S) FAILED${NC}"
  echo ""
  echo "Please fix the issues above before proceeding."
  echo ""
  exit 1
fi
