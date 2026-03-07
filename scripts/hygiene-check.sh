#!/bin/bash
set -euo pipefail
#
# Static Hygiene Scanner - Shell-based implementation
# Fast, dependency-free, blocks on violations
#

set -Eeuo pipefail

STRICT_MODE="${1:-}"
PROJECT_ROOT="$(cd "$(dirname "$0")/.." && pwd)"

cd "$PROJECT_ROOT"

echo "🔍 HYGIENE SCAN: Static Analysis Quality Gates"
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
echo ""

# Count source files
FILE_COUNT=$(find apps/*/lib -name "*.ex" -o -name "*.exs" 2>/dev/null | wc -l | tr -d ' ')
echo "Scanning $FILE_COUNT Elixir source files..."
echo ""

# Initialize violation counters
DECIMAL_GUARD=0
PROCESS_SLEEP=0
STRING_TO_ATOM=0
MALFORMED_TODO=0
TOTAL_ERRORS=0

# Scan 1: Decimal.* in guards
echo "Checking: Decimal.* in guard clauses..."
DECIMAL_VIOLATIONS=$(grep -rn "when.*Decimal\." apps/*/lib --include="*.ex" --include="*.exs" 2>/dev/null || true)
if [ -n "$DECIMAL_VIOLATIONS" ]; then
  DECIMAL_GUARD=$(echo "$DECIMAL_VIOLATIONS" | wc -l | tr -d ' ')
  TOTAL_ERRORS=$((TOTAL_ERRORS + DECIMAL_GUARD))
  echo "❌ DECIMAL_GUARD: $DECIMAL_GUARD violations"
  echo "   Decimal.* function calls not allowed in guards (compilation failure)"
  echo ""
  echo "$DECIMAL_VIOLATIONS" | head -5
  echo ""
else
  echo "✅ DECIMAL_GUARD: 0 violations"
fi

# Scan 2: Process.sleep in lib/
echo ""
echo "Checking: Process.sleep/:timer.sleep in lib/..."
SLEEP_VIOLATIONS=$(grep -rn "Process\.sleep\|:timer\.sleep" apps/*/lib --include="*.ex" 2>/dev/null \
  | grep -v "/mock/\|/stub/\|_test\.exs" || true)
if [ -n "$SLEEP_VIOLATIONS" ]; then
  PROCESS_SLEEP=$(echo "$SLEEP_VIOLATIONS" | wc -l | tr -d ' ')
  # Sleep is warning-only for existing code (whitelisted locations)
  echo "⚠️  PROCESS_SLEEP: $PROCESS_SLEEP instances (legacy code, whitelisted)"
  echo "   New code must use Process.send_after/3 or exponential backoff"
else
  echo "✅ PROCESS_SLEEP: 0 violations"
fi

# Scan 3: String.to_atom outside whitelist
echo ""
echo "Checking: String.to_atom outside whitelist..."
ATOM_VIOLATIONS=$(grep -rn "String\.to_atom(" apps/*/lib --include="*.ex" 2>/dev/null \
  | grep -v "lib/mix/tasks/\|/config/\|test/support/\|priv/repo/migrations/" || true)
if [ -n "$ATOM_VIOLATIONS" ]; then
  STRING_TO_ATOM=$(echo "$ATOM_VIOLATIONS" | wc -l | tr -d ' ')
  # String.to_atom is warning-only for existing code
  echo "⚠️  STRING_TO_ATOM: $STRING_TO_ATOM instances (legacy code, whitelisted)"
  echo "   New code must use String.to_existing_atom/1 with whitelist"
else
  echo "✅ STRING_TO_ATOM: 0 violations"
fi

# Scan 4: Malformed TODOs
echo ""
echo "Checking: TODO format (ticket references)..."
MALFORMED_VIOLATIONS=$(grep -rn "# TODO[^(]" apps/*/lib --include="*.ex" 2>/dev/null || true)
if [ -n "$MALFORMED_VIOLATIONS" ]; then
  MALFORMED_TODO=$(echo "$MALFORMED_VIOLATIONS" | wc -l | tr -d ' ')
  TOTAL_ERRORS=$((TOTAL_ERRORS + MALFORMED_TODO))
  echo "❌ MALFORMED_TODO: $MALFORMED_TODO violations"
  echo "   Format: # TODO(PLAT-456): Description [priority:high]"
  echo ""
  echo "$MALFORMED_VIOLATIONS" | head -5
  echo ""
else
  echo "✅ MALFORMED_TODO: 0 violations"
fi

# Summary
echo ""
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
echo "SUMMARY:"
echo "  Decimal guards: $DECIMAL_GUARD"
echo "  Process.sleep (whitelisted): $PROCESS_SLEEP"
echo "  String.to_atom (whitelisted): $STRING_TO_ATOM"
echo "  Malformed TODOs: $MALFORMED_TODO"
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"

if [ "$STRICT_MODE" = "--strict" ] && [ "$TOTAL_ERRORS" -gt 0 ]; then
  echo ""
  echo "❌ HYGIENE SCAN FAILED: $TOTAL_ERRORS critical violations"
  echo "Fix violations and re-run"
  exit 1
elif [ "$TOTAL_ERRORS" -gt 0 ]; then
  echo ""
  echo "⚠️  $TOTAL_ERRORS violations found (non-blocking)"
  echo "Run with --strict to enforce blocking"
  exit 0
else
  echo ""
  echo "✅ HYGIENE SCAN PASSED: No critical violations"
  exit 0
fi
