#!/usr/bin/env bash
set -euo pipefail
# scripts/ci/quality-dna-snapshot.sh
# Quality DNA Deployment Snapshot - Captures quality state at deployment time
#
# Authority: ARCHER SUPREME | Doctrine: NO MERCY, NO DOUBTS
# Purpose: Track quality evolution across production deployments
#         and prevent quality regression
#
# Modes:
#   snapshot  - Capture current quality state (post-deployment)
#   check     - Verify no regression from last deployment (pre-deployment)
#
# Exit codes:
#   0 - Success (snapshot captured or no regression detected)
#   1 - Quality regression detected (deployment should be blocked)
#   2 - Infrastructure error (non-quality failure)

set -Eeuo pipefail

# ─────────────────────────────────────────────────
# Configuration
# ─────────────────────────────────────────────────
QUALITY_DNA_DIR="${QUALITY_DNA_DIR:-.claude/quality-dna}"
CURRENT_STATE="${QUALITY_DNA_DIR}/current-state.json"
DEPLOY_HISTORY="${QUALITY_DNA_DIR}/deployment-history.json"
EVIDENCE_DIR="${EVIDENCE_DIR:-.aiad/evidence}"
SNAPSHOT_FILE="${EVIDENCE_DIR}/quality_dna_deployment_snapshot.json"
MAX_HISTORY_ENTRIES="${MAX_HISTORY_ENTRIES:-50}"
TIMESTAMP=$(date -u +%Y-%m-%dT%H:%M:%SZ)
MODE="${1:-snapshot}"

mkdir -p "$QUALITY_DNA_DIR" "$EVIDENCE_DIR"

echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
echo "QUALITY DNA - Deployment ${MODE^^}"
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
echo ""
echo "Timestamp: $TIMESTAMP"
echo "Commit: ${CI_COMMIT_SHORT_SHA:-$(git rev-parse --short HEAD 2>/dev/null || echo 'local')}"
echo "Pipeline: ${CI_PIPELINE_ID:-local}"
echo ""

# ─────────────────────────────────────────────────
# Collect Current Quality State
# ─────────────────────────────────────────────────
collect_quality_state() {
  echo "--- Collecting Quality State ---"

  # Run quality gates and capture output
  local quality_output
  quality_output=$(mix quality.gates 2>&1) || true

  # Parse quality score
  local quality_score
  quality_score=$(echo "$quality_output" | grep -oP 'QUALITY SCORE: \K[0-9]+' || echo "0")

  # Parse individual domain violations
  local domains='{}'

  parse_domain_count() {
    local name="$1"
    local pattern="$2"
    local count
    count=$(echo "$quality_output" | grep -i "$pattern" | grep -oP '[0-9]+ violations' | grep -oP '[0-9]+' | head -1 || echo "0")
    if [ -z "$count" ]; then count=0; fi
    echo "$count"
  }

  local compilation=$(parse_domain_count "compilation" "Compilation")
  local credo=$(parse_domain_count "credo" "Credo")
  local dialyzer=$(parse_domain_count "dialyzer" "Dialyzer")
  local memory_safety=$(parse_domain_count "memory_safety" "Memory Safety")
  local timing_patterns=$(parse_domain_count "timing_patterns" "Timing Patterns")
  local guard_functions=$(parse_domain_count "guard_functions" "Guard Functions")
  local todo_management=$(parse_domain_count "todo_management" "TODO Management")
  local regression=$(parse_domain_count "regression" "Regression Prevention")
  local typespec=$(parse_domain_count "typespec" "Typespec Coverage")
  local datetime=$(parse_domain_count "datetime" "DateTime Precision")
  local unsafe_map=$(parse_domain_count "unsafe_map" "Unsafe Map Access")
  local impl_coverage=$(parse_domain_count "impl_coverage" "@impl Coverage")
  local performance=$(parse_domain_count "performance" "Performance Benchmarks")
  local page_load=$(parse_domain_count "page_load" "Page Load Performance")
  local forbidden=$(parse_domain_count "forbidden" "Forbidden Patterns")

  local total_violations=$((compilation + credo + dialyzer + memory_safety + timing_patterns + guard_functions + todo_management + regression + typespec + datetime + unsafe_map + impl_coverage + performance + page_load + forbidden))

  echo "Quality Score: $quality_score"
  echo "Total Violations: $total_violations"

  # Export values for caller
  export QS_SCORE="$quality_score"
  export QS_TOTAL_VIOLATIONS="$total_violations"
  export QS_COMPILATION="$compilation"
  export QS_CREDO="$credo"
  export QS_DIALYZER="$dialyzer"
  export QS_MEMORY_SAFETY="$memory_safety"
  export QS_TIMING_PATTERNS="$timing_patterns"
  export QS_GUARD_FUNCTIONS="$guard_functions"
  export QS_TODO_MANAGEMENT="$todo_management"
  export QS_REGRESSION="$regression"
  export QS_TYPESPEC="$typespec"
  export QS_DATETIME="$datetime"
  export QS_UNSAFE_MAP="$unsafe_map"
  export QS_IMPL_COVERAGE="$impl_coverage"
  export QS_PERFORMANCE="$performance"
  export QS_PAGE_LOAD="$page_load"
  export QS_FORBIDDEN="$forbidden"
}

# ─────────────────────────────────────────────────
# Get Last Deployment Quality State
# ─────────────────────────────────────────────────
get_last_deployment() {
  if [ -f "$DEPLOY_HISTORY" ]; then
    python3 -c "
import json, sys
try:
    with open('$DEPLOY_HISTORY') as f:
        data = json.load(f)
    if data.get('deployments') and len(data['deployments']) > 0:
        last = data['deployments'][0]
        print(json.dumps(last))
    else:
        print('null')
except:
    print('null')
" 2>/dev/null || echo "null"
  else
    echo "null"
  fi
}

# ─────────────────────────────────────────────────
# Mode: CHECK (Pre-deployment regression detection)
# ─────────────────────────────────────────────────
if [ "$MODE" = "check" ]; then
  echo "--- Regression Check Mode ---"

  collect_quality_state

  LAST_DEPLOY=$(get_last_deployment)

  if [ "$LAST_DEPLOY" = "null" ]; then
    echo "No previous deployment found - skipping regression check"
    echo "Current quality score: $QS_SCORE"
    echo "REGRESSION CHECK: PASSED (no baseline)"
    exit 0
  fi

  LAST_SCORE=$(echo "$LAST_DEPLOY" | python3 -c "import json,sys; print(json.load(sys.stdin).get('quality_score', 0))" 2>/dev/null || echo "0")
  LAST_VIOLATIONS=$(echo "$LAST_DEPLOY" | python3 -c "import json,sys; print(json.load(sys.stdin).get('total_violations', 0))" 2>/dev/null || echo "0")
  LAST_COMMIT=$(echo "$LAST_DEPLOY" | python3 -c "import json,sys; print(json.load(sys.stdin).get('commit_short', 'unknown'))" 2>/dev/null || echo "unknown")

  echo "Last deployment: commit $LAST_COMMIT, score $LAST_SCORE, violations $LAST_VIOLATIONS"
  echo "Current state:   score $QS_SCORE, violations $QS_TOTAL_VIOLATIONS"

  # Regression detection
  REGRESSION=false
  REGRESSION_DETAILS=""

  if [ "$QS_SCORE" -lt "$LAST_SCORE" ]; then
    REGRESSION=true
    REGRESSION_DETAILS="Quality score dropped: $LAST_SCORE -> $QS_SCORE"
  fi

  if [ "$QS_TOTAL_VIOLATIONS" -gt "$LAST_VIOLATIONS" ]; then
    REGRESSION=true
    REGRESSION_DETAILS="${REGRESSION_DETAILS:+$REGRESSION_DETAILS; }New violations: $LAST_VIOLATIONS -> $QS_TOTAL_VIOLATIONS"
  fi

  # Write evidence
  cat > "$SNAPSHOT_FILE" << EOF
{
  "gate": "quality-dna-regression-check",
  "timestamp": "$TIMESTAMP",
  "pipeline_id": "${CI_PIPELINE_ID:-local}",
  "commit_sha": "${CI_COMMIT_SHA:-$(git rev-parse HEAD 2>/dev/null || echo 'unknown')}",
  "current_score": $QS_SCORE,
  "current_violations": $QS_TOTAL_VIOLATIONS,
  "last_deployment_score": $LAST_SCORE,
  "last_deployment_violations": $LAST_VIOLATIONS,
  "last_deployment_commit": "$LAST_COMMIT",
  "regression_detected": $REGRESSION,
  "regression_details": "$REGRESSION_DETAILS"
}
EOF

  echo ""
  if [ "$REGRESSION" = "true" ]; then
    echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
    echo "REGRESSION CHECK: FAILED - DEPLOYMENT BLOCKED"
    echo "Reason: $REGRESSION_DETAILS"
    echo "Fix required before deployment can proceed."
    echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
    exit 1
  else
    echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
    echo "REGRESSION CHECK: PASSED"
    echo "Quality maintained or improved ($LAST_SCORE -> $QS_SCORE)"
    echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
    exit 0
  fi
fi

# ─────────────────────────────────────────────────
# Mode: SNAPSHOT (Post-deployment capture)
# ─────────────────────────────────────────────────
echo "--- Snapshot Mode ---"

collect_quality_state

# Build deployment entry
DEPLOYMENT_ENTRY=$(cat << EOF
{
  "timestamp": "$TIMESTAMP",
  "pipeline_id": "${CI_PIPELINE_ID:-local}",
  "commit_sha": "${CI_COMMIT_SHA:-$(git rev-parse HEAD 2>/dev/null || echo 'unknown')}",
  "commit_short": "${CI_COMMIT_SHORT_SHA:-$(git rev-parse --short HEAD 2>/dev/null || echo 'unknown')}",
  "quality_score": $QS_SCORE,
  "total_violations": $QS_TOTAL_VIOLATIONS,
  "domains": {
    "compilation": $QS_COMPILATION,
    "credo": $QS_CREDO,
    "dialyzer": $QS_DIALYZER,
    "memory_safety": $QS_MEMORY_SAFETY,
    "timing_patterns": $QS_TIMING_PATTERNS,
    "guard_functions": $QS_GUARD_FUNCTIONS,
    "todo_management": $QS_TODO_MANAGEMENT,
    "regression_prevention": $QS_REGRESSION,
    "typespec_coverage": $QS_TYPESPEC,
    "datetime_precision": $QS_DATETIME,
    "unsafe_map_access": $QS_UNSAFE_MAP,
    "impl_coverage": $QS_IMPL_COVERAGE,
    "performance_benchmarks": $QS_PERFORMANCE,
    "page_load_performance": $QS_PAGE_LOAD,
    "forbidden_patterns": $QS_FORBIDDEN
  }
}
EOF
)

# Update deployment history (prepend, keep last N entries)
if [ -f "$DEPLOY_HISTORY" ]; then
  python3 -c "
import json, sys

new_entry = json.loads('''$DEPLOYMENT_ENTRY''')

with open('$DEPLOY_HISTORY') as f:
    history = json.load(f)

deployments = history.get('deployments', [])
deployments.insert(0, new_entry)
deployments = deployments[:$MAX_HISTORY_ENTRIES]

history['deployments'] = deployments
history['last_updated'] = '$TIMESTAMP'
history['total_deployments'] = history.get('total_deployments', 0) + 1

with open('$DEPLOY_HISTORY', 'w') as f:
    json.dump(history, f, indent=2)

print(f'History updated: {len(deployments)} entries, total deployments: {history[\"total_deployments\"]}')
" 2>/dev/null || {
    echo "Creating new deployment history..."
    cat > "$DEPLOY_HISTORY" << HIST_EOF
{
  "version": "1.0.0",
  "created_at": "$TIMESTAMP",
  "last_updated": "$TIMESTAMP",
  "total_deployments": 1,
  "deployments": [
    $DEPLOYMENT_ENTRY
  ]
}
HIST_EOF
  }
else
  echo "Creating new deployment history..."
  cat > "$DEPLOY_HISTORY" << HIST_EOF
{
  "version": "1.0.0",
  "created_at": "$TIMESTAMP",
  "last_updated": "$TIMESTAMP",
  "total_deployments": 1,
  "deployments": [
    $DEPLOYMENT_ENTRY
  ]
}
HIST_EOF
fi

# Update current-state.json with deployment info
python3 -c "
import json

new_entry = json.loads('''$DEPLOYMENT_ENTRY''')

try:
    with open('$CURRENT_STATE') as f:
        state = json.load(f)
except:
    state = {}

state['last_deployment'] = {
    'timestamp': '$TIMESTAMP',
    'pipeline_id': '${CI_PIPELINE_ID:-local}',
    'commit_short': '${CI_COMMIT_SHORT_SHA:-unknown}',
    'quality_score': $QS_SCORE,
    'total_violations': $QS_TOTAL_VIOLATIONS
}
state['quality_score'] = $QS_SCORE
state['last_check'] = '$TIMESTAMP'

with open('$CURRENT_STATE', 'w') as f:
    json.dump(state, f, indent=2)

print('Current state updated with deployment info')
" 2>/dev/null || echo "Warning: Could not update current-state.json"

# Write snapshot evidence
cat > "$SNAPSHOT_FILE" << EOF
{
  "gate": "quality-dna-snapshot",
  "timestamp": "$TIMESTAMP",
  "pipeline_id": "${CI_PIPELINE_ID:-local}",
  "commit_sha": "${CI_COMMIT_SHA:-$(git rev-parse HEAD 2>/dev/null || echo 'unknown')}",
  "quality_score": $QS_SCORE,
  "total_violations": $QS_TOTAL_VIOLATIONS,
  "domains": {
    "compilation": $QS_COMPILATION,
    "credo": $QS_CREDO,
    "dialyzer": $QS_DIALYZER,
    "memory_safety": $QS_MEMORY_SAFETY,
    "timing_patterns": $QS_TIMING_PATTERNS,
    "guard_functions": $QS_GUARD_FUNCTIONS,
    "todo_management": $QS_TODO_MANAGEMENT,
    "regression_prevention": $QS_REGRESSION,
    "typespec_coverage": $QS_TYPESPEC,
    "datetime_precision": $QS_DATETIME,
    "unsafe_map_access": $QS_UNSAFE_MAP,
    "impl_coverage": $QS_IMPL_COVERAGE,
    "performance_benchmarks": $QS_PERFORMANCE,
    "page_load_performance": $QS_PAGE_LOAD,
    "forbidden_patterns": $QS_FORBIDDEN
  }
}
EOF

echo ""
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
echo "QUALITY DNA SNAPSHOT: CAPTURED"
echo "Quality Score: $QS_SCORE / 100"
echo "Violations: $QS_TOTAL_VIOLATIONS"
echo "Evidence: $SNAPSHOT_FILE"
echo "History: $DEPLOY_HISTORY"
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
exit 0
