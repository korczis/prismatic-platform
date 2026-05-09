#!/usr/bin/env bash

# Doctrine Bypass Inventory Script
# Authority: ARCHER SUPREME (COSMIC CLEARANCE) — Pillar #22 TEAM
# Purpose: Produce machine-readable + human-readable inventory of all
#          doctrine bypass markers across the codebase.
# Usage:
#   scripts/stabilization/doctrine_bypass_inventory.sh           # default: production scope
#   scripts/stabilization/doctrine_bypass_inventory.sh --all     # include tests, docs
#   scripts/stabilization/doctrine_bypass_inventory.sh --json    # JSON output only
#
# Outputs:
#   tmp/stabilization/doctrine_bypass_inventory.json
#   stdout: tier-summary table
#
# Scope (default = production):
#   apps/**/lib/**/*.ex
#   apps/**/lib/**/*.exs
#   config/**
#   scripts/**
#   .githooks/**
# Excluded:
#   **/test/**
#   **/_build/**, **/deps/**
#   **/priv/**
#   docs/**
#   .aiad/policies/**         (policy definitions reference markers)
#   .githooks/pre-commit.d/47-bypass-counter  (hook itself defines patterns)
#   .githooks/pre-commit.d/46-team-no-bypass-check
#   docs/stabilization/**     (audit reports reference markers)

set -uo pipefail

INCLUDE_TESTS=0
JSON_ONLY=0

while [[ $# -gt 0 ]]; do
  case "$1" in
    --all)   INCLUDE_TESTS=1; shift ;;
    --json)  JSON_ONLY=1; shift ;;
    -h|--help)
      sed -n '1,30p' "$0"; exit 0 ;;
    *) shift ;;
  esac
done

OUT_JSON="tmp/stabilization/doctrine_bypass_inventory.json"
mkdir -p "$(dirname "$OUT_JSON")"

# Build prune args
PRUNE_PATHS=(
  "_build" "deps" "node_modules" ".elixir_ls" ".lexical_lsp"
  ".dialyxir_cache-1" ".cache" "tmp" "logs" ".tmp"
  "target" ".git"
)
if [[ "$INCLUDE_TESTS" -eq 0 ]]; then
  PRUNE_PATHS+=("test" "priv" "docs" ".aiad")
fi

build_prune() {
  local args=()
  for p in "${PRUNE_PATHS[@]}"; do
    args+=( -path "*/${p}" -o -path "${p}" )
    args+=( -o )
  done
  unset 'args[${#args[@]}-1]'
  echo "${args[@]}"
}

# Marker patterns: name|regex|tier|risk
# Tier 0 = must remove immediately
# Tier 1 = production correctness
# Tier 2 = tests/tooling
# Tier 3 = docs/historical

declare -a PATTERNS=(
  # Tier 0 — security & runtime safety
  "SEAL_HARDCODED_OK|SEAL:HARDCODED_OK|0|critical"
  "SEAL_CODE_EVAL_OK|SEAL:CODE_EVAL_OK|0|critical"
  "SEAL_SQL_OK|SEAL:SQL_OK|0|critical"
  "SEAL_SYSTEM_CMD_OK|SEAL:SYSTEM_CMD_OK|0|critical"
  "SEAL_OK_GENERIC|SEAL:[A-Z_]+_OK|0|high"
  "ZERO_RESCUE_OK|ZERO:RESCUE_OK|0|high"
  "ZERO_ATOM_OK|ZERO:ATOM_OK|0|high"
  "ZERO_OK_GENERIC|ZERO:[A-Z_]+_OK|0|high"
  # Tier 1 — production correctness
  "TODO_BARE|#[[:space:]]*TODO[^(]|1|medium"
  "FIXME|#[[:space:]]*FIXME\b|1|high"
  "HACK|#[[:space:]]*HACK\b|1|high"
  "XXX|#[[:space:]]*XXX\b|1|high"
  "STUB|#[[:space:]]*STUB\b|1|high"
  "PLACEHOLDER|#[[:space:]]*PLACEHOLDER\b|1|high"
  "TEMPORARY|#[[:space:]]*TEMPORARY\b|1|medium"
  "WORKAROUND|#[[:space:]]*WORKAROUND\b|1|medium"
  "QUICKFIX|#[[:space:]]*QUICKFIX\b|1|medium"
  "MOCK_PROD|#[[:space:]]*MOCK\b|1|medium"
  "FAKE_PROD|#[[:space:]]*FAKE\b|1|medium"
  "DUMMY_PROD|#[[:space:]]*DUMMY\b|1|medium"
  "DOCS_NO_DOC_OK|DOCS:NO_DOC_OK|1|medium"
  "DOCS_NO_SPEC_OK|DOCS:NO_SPEC_OK|1|medium"
  "OTEL_NO_LOGGING_OK|OTEL:NO_LOGGING_OK|1|medium"
  "PERF_OK_GENERIC|PERF:[A-Z_]+_OK|1|medium"
  "CREDO_DISABLE_FILE|credo:disable-for-this-file|1|medium"
  "CREDO_DISABLE_LINE|credo:disable-for-next-line|1|low"
  "CREDO_DISABLE_LINES|credo:disable-for-lines|1|low"
  "DIALYZER_NOWARN|@dialyzer.*nowarn|1|low"
  "SOBELOW_SKIP|sobelow_skip|1|medium"
  "SOBELOW_SKIP2|sobelow:skip|1|medium"
  "COVERALLS_IGNORE|coveralls-ignore|2|low"
  # Tier 2 — test/property exemptions
  "TACH_EXEMPT|TACH:EXEMPT|2|low"
  "TACH_PROPERTY_OK|TACH:PROPERTY_OK|2|low"
  "TACH_OK_GENERIC|TACH:[A-Z_]+_OK|2|low"
  # Generic doctrine wildcards (catches new families)
  "BYPASS_TOKEN|BYPASS:[A-Z_]+|0|high"
  "EXEMPT_TOKEN|EXEMPT:[A-Z_]+|0|high"
  "WAIVE_TOKEN|WAIVE:[A-Z_]+|0|high"
  "SUPPRESS_TOKEN|SUPPRESS:[A-Z_]+|0|high"
  "QDP_OK_GENERIC|QDP:[A-Z_]+_OK|1|medium"
  "TEAM_OK_GENERIC|TEAM:[A-Z_]+_OK|1|medium"
  "ARCH_OK_GENERIC|ARCH:[A-Z_]+_OK|1|medium"
  "TEMP_OK_GENERIC|TEMP:[A-Z_]+_OK|1|medium"
  "LEGACY_OK_GENERIC|LEGACY:[A-Z_]+_OK|1|medium"
)

# Build path filter
PATH_FILTER='apps/*/lib/'
if [[ "$INCLUDE_TESTS" -eq 1 ]]; then
  PATH_FILTER='(apps/[^/]+/(lib|test)/|config/|scripts/|\.githooks/)'
fi

# Helper to count + collect
count_pattern() {
  local pat="$1"
  if [[ "$INCLUDE_TESTS" -eq 1 ]]; then
    grep -rn -E "$pat" \
      --include='*.ex' --include='*.exs' --include='*.exs' \
      apps/ config/ scripts/ .githooks/ 2>/dev/null | \
      grep -vE '(_build|deps|node_modules|\.elixir_ls|priv/data|priv/static|\.aiad/policies/|docs/stabilization/|\.githooks/pre-commit\.d/47-bypass-counter|\.githooks/pre-commit\.d/46-team-no-bypass-check)' || true
  else
    grep -rn -E "$pat" \
      --include='*.ex' --include='*.exs' \
      apps/ config/ scripts/ 2>/dev/null | \
      grep -E '/lib/' | \
      grep -vE '(_build|deps|node_modules|\.elixir_ls|priv/data|priv/static)' || true
  fi
}

# Output JSON
exec 3>"$OUT_JSON"
echo "{" >&3
echo "  \"timestamp\": \"$(date -u +%Y-%m-%dT%H:%M:%SZ)\"," >&3
echo "  \"branch\": \"$(git rev-parse --abbrev-ref HEAD 2>/dev/null || echo unknown)\"," >&3
echo "  \"head\": \"$(git rev-parse HEAD 2>/dev/null || echo unknown)\"," >&3
echo "  \"scope\": \"$([ "$INCLUDE_TESTS" -eq 1 ] && echo 'all' || echo 'production')\"," >&3
echo "  \"markers\": [" >&3

declare -A TIER_COUNT
TIER_COUNT[0]=0; TIER_COUNT[1]=0; TIER_COUNT[2]=0; TIER_COUNT[3]=0
TOTAL=0
FIRST_ROW=1

for entry in "${PATTERNS[@]}"; do
  IFS='|' read -r name pat tier risk <<< "$entry"
  hits=$(count_pattern "$pat")
  if [[ -z "$hits" ]]; then
    count=0
  else
    count=$(echo "$hits" | wc -l | tr -d ' ')
  fi
  TIER_COUNT[$tier]=$((TIER_COUNT[$tier] + count))
  TOTAL=$((TOTAL + count))

  if [[ "$FIRST_ROW" -eq 0 ]]; then echo "    ," >&3; fi
  FIRST_ROW=0
  echo "    {" >&3
  echo "      \"marker\": \"$name\"," >&3
  echo "      \"pattern\": $(printf '%s' "$pat" | python3 -c 'import sys,json;print(json.dumps(sys.stdin.read()))' 2>/dev/null || echo "\"$pat\"")," >&3
  echo "      \"tier\": $tier," >&3
  echo "      \"risk\": \"$risk\"," >&3
  echo "      \"count\": $count" >&3
  echo -n "    }" >&3
done
echo "" >&3
echo "  ]," >&3
echo "  \"summary\": {" >&3
echo "    \"total\": $TOTAL," >&3
echo "    \"tier_0\": ${TIER_COUNT[0]}," >&3
echo "    \"tier_1\": ${TIER_COUNT[1]}," >&3
echo "    \"tier_2\": ${TIER_COUNT[2]}," >&3
echo "    \"tier_3\": ${TIER_COUNT[3]}" >&3
echo "  }" >&3
echo "}" >&3
exec 3>&-

if [[ "$JSON_ONLY" -eq 1 ]]; then
  cat "$OUT_JSON"
  exit 0
fi

# Human-readable summary
echo ""
echo "=== Doctrine Bypass Inventory ==="
echo "Branch: $(git rev-parse --abbrev-ref HEAD 2>/dev/null)"
echo "HEAD:   $(git rev-parse HEAD 2>/dev/null)"
echo "Scope:  $([ "$INCLUDE_TESTS" -eq 1 ] && echo 'all (incl. tests, configs, hooks)' || echo 'production (apps/*/lib only)')"
echo ""
echo "TIER  COUNT"
echo "----  -----"
printf "  0   %5d  (security + runtime safety — must remove)\n" "${TIER_COUNT[0]}"
printf "  1   %5d  (production correctness — TODO/FIXME/HACK/STUB/credo)\n" "${TIER_COUNT[1]}"
printf "  2   %5d  (test/property exemptions)\n" "${TIER_COUNT[2]}"
printf "  3   %5d  (docs/historical)\n" "${TIER_COUNT[3]}"
echo "----  -----"
printf "TOTAL %5d\n" "$TOTAL"
echo ""
echo "JSON written to: $OUT_JSON"
