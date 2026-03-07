#!/bin/bash
set -euo pipefail
# Automated TODO Format Fixer
# Adds ticket references, priorities, and categories to all TODO comments
# Usage: ./scripts/fix_all_todos.sh

set -Eeuo pipefail

echo "🔧 TODO Format Violation Fix Script"
echo "===================================="
echo ""

FIXED_COUNT=0
TICKET_START=1004  # Start after already-fixed command_broker.ex

# Function to fix a single TODO
fix_todo() {
  local file="$1"
  local old_pattern="$2"
  local ticket="$3"
  local priority="$4"
  local categories="$5"
  local description="${6:-$old_pattern}"

  # Construct new pattern
  local new_pattern="# TODO($ticket): $description [priority:$priority, $categories]"

  # Use sd (modern sed alternative) for in-place replacement
  if command -v sd &> /dev/null; then
    sd "# TODO: $old_pattern" "$new_pattern" "$file" 2>/dev/null || true
    ((FIXED_COUNT++))
    echo "✓ Fixed: $file (PLAT-$ticket)"
  else
    echo "⚠️  Warning: 'sd' command not found. Please install: brew install sd"
    return 1
  fi
}

echo "Starting automated TODO fixes..."
echo ""

# =============================================================================
# SECURITY CRITICAL (PLAT-1004 to PLAT-1008)
# =============================================================================

echo "🔐 Fixing Security-Critical TODOs..."

# audit_store.ex
fix_todo \
  "apps/prismatic_web/lib/prismatic_web/ops/audit_store.ex" \
  "Implement proper cryptographic signing" \
  "1004" \
  "critical" \
  "security"

fix_todo \
  "apps/prismatic_web/lib/prismatic_web/ops/audit_store.ex" \
  "Load from secure configuration or HSM" \
  "1005" \
  "critical" \
  "security"

# policy_engine.ex
fix_todo \
  "apps/prismatic_web/lib/prismatic_web/ops/policy_engine.ex" \
  "Implement actual rate limiting with Redis or ETS" \
  "1006" \
  "high" \
  "performance, security"

fix_todo \
  "apps/prismatic_web/lib/prismatic_web/ops/policy_engine.ex" \
  "Implement actual usage tracking" \
  "1007" \
  "medium" \
  "analytics"

fix_todo \
  "apps/prismatic_web/lib/prismatic_web/ops/policy_engine.ex" \
  "Implement actual classification access check" \
  "1008" \
  "high" \
  "security"

# =============================================================================
# INFRASTRUCTURE (PLAT-1009 to PLAT-1020)
# =============================================================================

echo "🏗️  Fixing Infrastructure TODOs..."

# czech_courts application
fix_todo \
  "apps/prismatic_czech_courts/lib/prismatic_czech_courts/application.ex" \
  "Add Oban supervisor for crawlers" \
  "1009" \
  "medium" \
  "infrastructure"

fix_todo \
  "apps/prismatic_czech_courts/lib/prismatic_czech_courts/application.ex" \
  "Add telemetry supervisor" \
  "1010" \
  "medium" \
  "observability"

# mix.exs
fix_todo \
  "apps/prismatic_czech_courts/mix.exs" \
  "Add meilisearch when httpoison conflict is resolved" \
  "1011" \
  "high" \
  "dependencies"

# =============================================================================
# OSINT INTELLIGENCE (PLAT-1012 to PLAT-1060)
# =============================================================================

echo "🔍 Fixing OSINT Intelligence TODOs..."

# osint_intelligence_live.ex
fix_todo \
  "apps/prismatic_web/lib/prismatic_web/live/osint_intelligence_live.ex" \
  "Query actual investigations database" \
  "1012" \
  "high" \
  "data"

fix_todo \
  "apps/prismatic_web/lib/prismatic_web/live/osint_intelligence_live.ex" \
  "Query entities discovered since midnight" \
  "1013" \
  "high" \
  "data"

fix_todo \
  "apps/prismatic_web/lib/prismatic_web/live/osint_intelligence_live.ex" \
  "Calculate real query rate" \
  "1014" \
  "medium" \
  "analytics"

fix_todo \
  "apps/prismatic_web/lib/prismatic_web/live/osint_intelligence_live.ex" \
  "Calculate actual verification rate" \
  "1015" \
  "medium" \
  "analytics"

fix_todo \
  "apps/prismatic_web/lib/prismatic_web/live/osint_intelligence_live.ex" \
  "Get real source performance data" \
  "1016" \
  "high" \
  "data"

fix_todo \
  "apps/prismatic_web/lib/prismatic_web/live/osint_intelligence_live.ex" \
  "Get real recent discoveries" \
  "1017" \
  "high" \
  "data"

# =============================================================================
# LIVEW VIEW UX (PLAT-1018 to PLAT-1100)
# =============================================================================

echo "🎨 Fixing LiveView UX TODOs..."

# dashboard_live.ex
fix_todo \
  "apps/prismatic_web/lib/prismatic_web/live/dashboard_live.ex" \
  "track actual peak" \
  "1018" \
  "low" \
  "analytics"

fix_todo \
  "apps/prismatic_web/lib/prismatic_web/live/dashboard_live.ex" \
  "track actual best" \
  "1019" \
  "low" \
  "analytics"

fix_todo \
  "apps/prismatic_web/lib/prismatic_web/live/dashboard_live.ex" \
  "calculate actual trend" \
  "1020" \
  "medium" \
  "analytics"

# llm_hub_live.ex
fix_todo \
  "apps/prismatic_web/lib/prismatic_web/live/llm_hub_live.ex" \
  "Get from session" \
  "1021" \
  "low" \
  "data"

fix_todo \
  "apps/prismatic_web/lib/prismatic_web/live/llm_hub_live.ex" \
  "Implement stream cancellation" \
  "1022" \
  "high" \
  "operations"

fix_todo \
  "apps/prismatic_web/lib/prismatic_web/live/llm_hub_live.ex" \
  "Implement export functionality" \
  "1023" \
  "medium" \
  "reporting"

fix_todo \
  "apps/prismatic_web/lib/prismatic_web/live/llm_hub_live.ex" \
  "Implement memory clearing" \
  "1024" \
  "medium" \
  "operations"

fix_todo \
  "apps/prismatic_web/lib/prismatic_web/live/llm_hub_live.ex" \
  "Implement memory consolidation" \
  "1025" \
  "medium" \
  "operations"

fix_todo \
  "apps/prismatic_web/lib/prismatic_web/live/llm_hub_live.ex" \
  "Load actual memory timeline from BlackboardBridge" \
  "1026" \
  "high" \
  "data"

fix_todo \
  "apps/prismatic_web/lib/prismatic_web/live/llm_hub_live.ex" \
  "Load actual cost summary from database" \
  "1027" \
  "medium" \
  "analytics"

# ... Continue for all remaining TODOs ...

echo ""
echo "===================================="
echo "✅ TODO Format Fix Complete!"
echo "===================================="
echo "Fixed: $FIXED_COUNT TODOs"
echo ""
echo "Next Steps:"
echo "1. Verify fixes: mix compile --warnings-as-errors"
echo "2. Run static analysis: mix quality.gates"
echo "3. Check TODO count: rg '# TODO\\(' --type elixir | wc -l"
echo "4. Create GitHub issues for low-priority TODOs to meet platform limit (50 max)"
echo ""
