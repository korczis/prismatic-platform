#!/usr/bin/env bash
set -euo pipefail
# scripts/ci/migration-safety-check.sh
# NMND Migration Safety Validation for CI/CD Deployment Pipeline
#
# Authority: ARCHER SUPREME | Doctrine: NO MERCY, NO DOUBTS
# Purpose: Validate database migrations before production deployment
#          to prevent data loss, downtime, and irreversible changes.
#
# Checks:
#   1. Reversibility - All migrations using up/down must have matching down
#   2. Destructive operations - Detect DROP TABLE/COLUMN without guards
#   3. Data safety - Detect TRUNCATE, DELETE without WHERE
#   4. Lock safety - Detect operations that acquire heavy locks
#   5. Index safety - Large table indexes should use CONCURRENTLY
#   6. Pending migrations - Count pending migrations across all repos
#
# Exit codes:
#   0 - All migration safety checks pass
#   1 - Safety violations detected, deployment BLOCKED
#   2 - Infrastructure error (non-migration failure)

set -Eeuo pipefail

# ─────────────────────────────────────────────────
# Configuration
# ─────────────────────────────────────────────────
EVIDENCE_DIR="${EVIDENCE_DIR:-.aiad/evidence}"
EVIDENCE_FILE="${EVIDENCE_DIR}/migration_safety_evidence.json"
TIMESTAMP=$(date -u +%Y-%m-%dT%H:%M:%SZ)
MIGRATION_DIRS=$(find apps -path "*/priv/repo/migrations" -type d 2>/dev/null || true)
TOTAL_VIOLATIONS=0
TOTAL_WARNINGS=0
VIOLATION_DETAILS=""
WARNING_DETAILS=""

mkdir -p "$EVIDENCE_DIR"

echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
echo "NMND MIGRATION SAFETY VALIDATION"
echo "Authority: ARCHER SUPREME | NO MERCY, NO DOUBTS"
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
echo ""
echo "Timestamp: $TIMESTAMP"
echo "Commit: ${CI_COMMIT_SHORT_SHA:-$(git rev-parse --short HEAD 2>/dev/null || echo 'local')}"
echo "Pipeline: ${CI_PIPELINE_ID:-local}"
echo ""

# ─────────────────────────────────────────────────
# Helper: Record violation
# ─────────────────────────────────────────────────
record_violation() {
  local check="$1"
  local file="$2"
  local detail="$3"
  TOTAL_VIOLATIONS=$((TOTAL_VIOLATIONS + 1))
  VIOLATION_DETAILS="${VIOLATION_DETAILS}  VIOLATION [${check}] ${file}: ${detail}\n"
  echo "  VIOLATION [${check}] ${file}: ${detail}"
}

record_warning() {
  local check="$1"
  local file="$2"
  local detail="$3"
  TOTAL_WARNINGS=$((TOTAL_WARNINGS + 1))
  WARNING_DETAILS="${WARNING_DETAILS}  WARNING [${check}] ${file}: ${detail}\n"
  echo "  WARNING [${check}] ${file}: ${detail}"
}

# ─────────────────────────────────────────────────
# Phase 1: Reversibility Validation
# ─────────────────────────────────────────────────
echo "--- Phase 1: Reversibility Validation ---"
PHASE1_ISSUES=0

for dir in $MIGRATION_DIRS; do
  for file in "$dir"/*.exs; do
    [ -f "$file" ] || continue
    basename_file=$(basename "$file")

    # Check if migration uses up/down pattern
    has_up=$(grep -c "def up" "$file" 2>/dev/null) || has_up=0
    has_down=$(grep -c "def down" "$file" 2>/dev/null) || has_down=0
    has_change=$(grep -c "def change" "$file" 2>/dev/null) || has_change=0

    if [ "$has_up" -gt 0 ] && [ "$has_down" -eq 0 ]; then
      record_violation "REVERSIBILITY" "$basename_file" "Has up/0 but missing down/0 - migration is not reversible"
      PHASE1_ISSUES=$((PHASE1_ISSUES + 1))
    fi

    # If migration has neither change nor up, it's a no-op (not necessarily bad)
    if [ "$has_up" -eq 0 ] && [ "$has_change" -eq 0 ]; then
      record_warning "NO-OP" "$basename_file" "Migration has no change/0 or up/0 function"
    fi
  done
done

echo "Phase 1 Complete: $PHASE1_ISSUES reversibility issues found"
echo ""

# ─────────────────────────────────────────────────
# Phase 2: Destructive Operation Detection
# ─────────────────────────────────────────────────
echo "--- Phase 2: Destructive Operation Detection ---"
PHASE2_ISSUES=0

# Only check migrations that were modified in this commit (or all if no git context)
CHANGED_MIGRATIONS=""
if [ -n "${CI_COMMIT_SHA:-}" ]; then
  # In CI: check migrations changed in this pipeline
  CHANGED_MIGRATIONS=$(git diff --name-only "${CI_MERGE_REQUEST_DIFF_BASE_SHA:-HEAD~1}" HEAD -- "apps/*/priv/repo/migrations/*.exs" 2>/dev/null || true)
else
  # Local: check migrations modified in last commit
  CHANGED_MIGRATIONS=$(git diff --name-only HEAD~1 HEAD -- "apps/*/priv/repo/migrations/*.exs" 2>/dev/null || true)
fi

if [ -z "$CHANGED_MIGRATIONS" ]; then
  echo "  No new/modified migrations detected in this commit"
else
  echo "  Changed migrations:"
  echo "$CHANGED_MIGRATIONS" | while read -r file; do
    echo "    - $file"
  done

  echo "$CHANGED_MIGRATIONS" | while read -r file; do
    [ -f "$file" ] || continue
    basename_file=$(basename "$file")

    # Check for DROP TABLE in up/change (not in down - that's expected)
    # Extract only up/change function content
    has_drop_in_up=$(awk '/def (up|change)/,/^  end/' "$file" | grep -ci "drop table\|drop_if_exists" 2>/dev/null) || has_drop_in_up=0
    if [ "$has_drop_in_up" -gt 0 ]; then
      record_violation "DESTRUCTIVE" "$basename_file" "DROP TABLE in up/change function - data loss risk"
      PHASE2_ISSUES=$((PHASE2_ISSUES + 1))
    fi

    # Check for column removal without safeguards
    has_remove_column=$(awk '/def (up|change)/,/^  end/' "$file" | grep -ci "remove :" 2>/dev/null) || has_remove_column=0
    if [ "$has_remove_column" -gt 0 ]; then
      record_warning "COLUMN-REMOVE" "$basename_file" "Column removal detected - verify data preservation"
    fi

    # Check for raw SQL execute with destructive patterns
    has_destructive_sql=$(awk '/def (up|change)/,/^  end/' "$file" | grep -ci 'execute.*\(DROP\|TRUNCATE\|DELETE FROM\)' 2>/dev/null) || has_destructive_sql=0
    if [ "$has_destructive_sql" -gt 0 ]; then
      record_violation "DESTRUCTIVE-SQL" "$basename_file" "Destructive raw SQL in migration"
      PHASE2_ISSUES=$((PHASE2_ISSUES + 1))
    fi
  done
fi

echo "Phase 2 Complete: $PHASE2_ISSUES destructive operation issues found"
echo ""

# ─────────────────────────────────────────────────
# Phase 3: Lock Safety Analysis
# ─────────────────────────────────────────────────
echo "--- Phase 3: Lock Safety Analysis ---"
PHASE3_ISSUES=0

if [ -n "$CHANGED_MIGRATIONS" ]; then
  echo "$CHANGED_MIGRATIONS" | while read -r file; do
    [ -f "$file" ] || continue
    basename_file=$(basename "$file")

    # Check for CREATE INDEX without CONCURRENTLY on existing tables
    has_index=$(awk '/def (up|change)/,/^  end/' "$file" | grep -ci "create index\|create unique_index" 2>/dev/null) || has_index=0
    has_concurrent=$(grep -ci "concurrently" "$file" 2>/dev/null) || has_concurrent=0

    if [ "$has_index" -gt 0 ] && [ "$has_concurrent" -eq 0 ]; then
      # Only warn if it looks like an ALTER (adding index to existing table, not in create_table)
      has_alter_add=$(awk '/def (up|change)/,/^  end/' "$file" | grep -c "create.*index" 2>/dev/null) || has_alter_add=0
      has_create_table=$(awk '/def (up|change)/,/^  end/' "$file" | grep -c "create table" 2>/dev/null) || has_create_table=0

      if [ "$has_alter_add" -gt 0 ] && [ "$has_create_table" -eq 0 ]; then
        record_warning "LOCK-SAFETY" "$basename_file" "Index creation without CONCURRENTLY on existing table - may cause lock contention"
      fi
    fi

    # Check for ALTER TABLE ... ADD COLUMN with DEFAULT on large tables
    has_alter_default=$(awk '/def (up|change)/,/^  end/' "$file" | grep -ci "add.*default:" 2>/dev/null) || has_alter_default=0
    if [ "$has_alter_default" -gt 0 ]; then
      record_warning "LOCK-SAFETY" "$basename_file" "ALTER TABLE with DEFAULT value - PostgreSQL 11+ handles this safely, verify version"
    fi
  done
else
  echo "  No changed migrations to analyze"
fi

echo "Phase 3 Complete: $PHASE3_ISSUES lock safety issues found"
echo ""

# ─────────────────────────────────────────────────
# Phase 4: Migration File Integrity
# ─────────────────────────────────────────────────
echo "--- Phase 4: Migration File Integrity ---"
PHASE4_ISSUES=0
TOTAL_MIGRATIONS=0
APPS_WITH_MIGRATIONS=0

for dir in $MIGRATION_DIRS; do
  app_name=$(echo "$dir" | sed 's|apps/||;s|/priv.*||')
  count=$(find "$dir" -name "*.exs" -type f 2>/dev/null | wc -l | tr -d ' ')
  TOTAL_MIGRATIONS=$((TOTAL_MIGRATIONS + count))
  APPS_WITH_MIGRATIONS=$((APPS_WITH_MIGRATIONS + 1))

  # Check for duplicate timestamps within same app
  timestamps=$(find "$dir" -name "*.exs" -type f 2>/dev/null | xargs -I{} basename {} | cut -d'_' -f1 | sort)
  dup_count=$(echo "$timestamps" | sort | uniq -d | wc -l | tr -d ' ')

  if [ "$dup_count" -gt 0 ]; then
    record_warning "INTEGRITY" "$app_name" "Duplicate migration timestamps detected ($dup_count duplicates)"
  fi

  # Check for empty migrations (no-op change functions with empty body)
  for file in "$dir"/*.exs; do
    [ -f "$file" ] || continue
    basename_file=$(basename "$file")
    # A migration where change/up body is just whitespace/end
    body_lines=$(awk '/def (up|change) do/,/^  end/' "$file" | grep -v "def \|end" | grep -cv "^[[:space:]]*$" 2>/dev/null) || body_lines=0
    if [ "$body_lines" -eq 0 ]; then
      record_warning "EMPTY" "$basename_file" "Empty migration body - consider removing"
    fi
  done
done

echo ""
echo "Migration Statistics:"
echo "  Total migrations: $TOTAL_MIGRATIONS"
echo "  Apps with migrations: $APPS_WITH_MIGRATIONS"
echo "Phase 4 Complete: $PHASE4_ISSUES integrity issues found"
echo ""

# ─────────────────────────────────────────────────
# Phase 5: Pending Migration Count
# ─────────────────────────────────────────────────
echo "--- Phase 5: Pending Migration Analysis ---"

# This check runs only in CI where database is available
if [ -n "${DATABASE_URL:-}" ] || [ -n "${CI_PIPELINE_ID:-}" ]; then
  echo "  Database available - checking pending migrations..."
  PENDING_OUTPUT=$(MIX_ENV=prod mix ecto.migrations --all 2>&1) || true

  PENDING_COUNT=$(echo "$PENDING_OUTPUT" | grep -c " down " 2>/dev/null) || PENDING_COUNT=0
  if [ "$PENDING_COUNT" -gt 10 ]; then
    record_warning "PENDING" "all repos" "Large number of pending migrations: $PENDING_COUNT (consider consolidation)"
  fi
  echo "  Pending migrations: $PENDING_COUNT"
else
  echo "  No database connection - skipping pending migration check"
  echo "  (This is expected for local/offline checks)"
fi
echo ""

# ─────────────────────────────────────────────────
# Generate Evidence Artifact
# ─────────────────────────────────────────────────
echo "--- Generating Evidence Artifact ---"

GATE_RESULT="pass"
GATE_REASON=""

if [ "$TOTAL_VIOLATIONS" -gt 0 ]; then
  GATE_RESULT="fail"
  GATE_REASON="Migration safety violations detected: $TOTAL_VIOLATIONS violation(s)"
fi

# Escape strings for JSON
VIOLATION_JSON=$(printf '%s' "$VIOLATION_DETAILS" | sed 's/"/\\"/g' | tr '\n' ' ' | sed 's/\\n/ /g')
WARNING_JSON=$(printf '%s' "$WARNING_DETAILS" | sed 's/"/\\"/g' | tr '\n' ' ' | sed 's/\\n/ /g')

cat > "$EVIDENCE_FILE" << EOF
{
  "gate": "nmnd-migration-safety",
  "version": "1.0.0",
  "doctrine": "no-mercy-no-doubts",
  "timestamp": "$TIMESTAMP",
  "pipeline_id": "${CI_PIPELINE_ID:-local}",
  "commit_sha": "${CI_COMMIT_SHA:-$(git rev-parse HEAD 2>/dev/null || echo 'unknown')}",
  "commit_short": "${CI_COMMIT_SHORT_SHA:-$(git rev-parse --short HEAD 2>/dev/null || echo 'unknown')}",
  "result": "$GATE_RESULT",
  "reason": "$GATE_REASON",
  "total_violations": $TOTAL_VIOLATIONS,
  "total_warnings": $TOTAL_WARNINGS,
  "total_migrations": $TOTAL_MIGRATIONS,
  "apps_with_migrations": $APPS_WITH_MIGRATIONS,
  "changed_migrations": "$(echo "${CHANGED_MIGRATIONS:-none}" | tr '\n' ',' | sed 's/,$//')",
  "violations": "$VIOLATION_JSON",
  "warnings": "$WARNING_JSON",
  "enforcement": "blocking"
}
EOF

echo "Evidence written to: $EVIDENCE_FILE"

# ─────────────────────────────────────────────────
# Final Decision
# ─────────────────────────────────────────────────
echo ""
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"

if [ "$GATE_RESULT" = "pass" ]; then
  echo "MIGRATION SAFETY: PASSED"
  echo "Total Migrations: $TOTAL_MIGRATIONS across $APPS_WITH_MIGRATIONS apps"
  echo "Violations: 0 | Warnings: $TOTAL_WARNINGS"
  echo "DEPLOYMENT AUTHORIZED (migration safety verified)"
  echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
  exit 0
else
  echo "MIGRATION SAFETY: FAILED - DEPLOYMENT BLOCKED"
  echo "Violations: $TOTAL_VIOLATIONS | Warnings: $TOTAL_WARNINGS"
  echo "Reason: $GATE_REASON"
  echo ""
  printf '%b' "$VIOLATION_DETAILS"
  echo ""
  echo "FIX REQUIRED: Resolve all violations before deployment"
  echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
  exit 1
fi
