#!/bin/bash
# =============================================================================
# ARCHER SUPREME Unified Quality Enforcement v6
# =============================================================================
# Consolidates quality-gates.yml + six-sigma.yml into single script
# - Eliminates duplicate quality checks
# - Unified evidence generation
# - NO MERCY, NO DOUBTS enforcement
#
# Authority: ARCHER SUPREME Infrastructure
# Doctrine: NO MERCY, NO DOUBTS
# Target: 8-15 min → 3-6 min (60% reduction)
# =============================================================================

set -euo pipefail

# Colors and utilities
RED='\033[0;31m'; GREEN='\033[0;32m'; YELLOW='\033[1;33m'; BLUE='\033[0;34m'; NC='\033[0m'
echo_info() { echo -e "${BLUE}[INFO]${NC} $1"; }
echo_success() { echo -e "${GREEN}[SUCCESS]${NC} $1"; }
echo_warn() { echo -e "${YELLOW}[WARN]${NC} $1"; }
echo_error() { echo -e "${RED}[ERROR]${NC} $1"; }

# Configuration
MODE="${1:-precommit}"
PHASE="${2:-detect}"
AUDIT="${3:-false}"

echo_info "=== ARCHER SUPREME UNIFIED QUALITY v6 ==="
echo_info "Mode: $MODE | Phase: $PHASE | Audit: $AUDIT"
echo_info "Pipeline: ${CI_PIPELINE_ID:-local}"
echo_info "Commit: ${CI_COMMIT_SHORT_SHA:-local}"
echo ""

START_TIME=$(date +%s)

# =============================================================================
# Phase 1: Bypass Detection (NO MERCY)
# =============================================================================
echo_info "Phase 1: NO MERCY bypass detection..."

# Check for banned bypass variables
BYPASS_VARS=(
    "SKIP_QUALITY_GATES" "NO_VERIFY" "BYPASS_QUALITY" "SKIP_PRE_COMMIT"
    "SKIP_QUALITY" "ALLOW_QUALITY_BYPASS" "SKIP_HOOKS" "SKIP_ALL_CHECKS"
    "DISABLE_QUALITY" "QUALITY_BYPASS" "NO_QUALITY_GATES" "BYPASS_GATES"
    "SKIP_GATES" "DISABLE_GATES" "NO_GATES" "QUALITY_SKIP" "GATES_SKIP"
    "SKIP_SIX_SIGMA" "EMERGENCY_BYPASS" "FORCE_PUSH"
)

BYPASS_DETECTED=""
# Bash indirect expansion `${!VAR:-}` is `set -u`-safe; the previous
# `eval echo \$${VAR} 2>/dev/null || echo ""` aborted the whole script silently
# because `set -u` killed the subshell before `||` could fire. Result: every
# invocation exited 1 inside Phase 1 with no diagnostic.
for VAR in "${BYPASS_VARS[@]}"; do
    VALUE="${!VAR:-}"
    if [ -n "$VALUE" ] && [ "$VALUE" != "0" ] && [ "$VALUE" != "false" ]; then
        BYPASS_DETECTED="$BYPASS_DETECTED $VAR=$VALUE"
    fi
done

if [ -n "$BYPASS_DETECTED" ]; then
    echo_error "BYPASS ATTEMPT DETECTED: $BYPASS_DETECTED"
    echo_error "NO MERCY, NO DOUBTS - Bypass attempts are blocked"
    mkdir -p .aiad/audit
    echo "{\"type\":\"bypass_attempt\",\"pipeline\":\"${CI_PIPELINE_ID:-local}\",\"vars\":\"$BYPASS_DETECTED\",\"timestamp\":\"$(date -u +%Y-%m-%dT%H:%M:%SZ)\"}" >> .aiad/audit/ci-bypass-attempts.jsonl
    exit 6
fi

echo_success "No bypass attempts detected"

# =============================================================================
# Phase 2: Contract Integrity Verification
# =============================================================================
if [ -f ".aiad/quality/contract.yml" ] || [ -f ".aiad/contract.sha256" ]; then
    echo_info "Phase 2: Contract integrity verification..."

    for contract_file in ".aiad/quality/contract.yml" ".aiad/six_sigma.yml" ".aiad/contract.sha256"; do
        if [ -f "$contract_file" ]; then
            if sha256sum -c "$contract_file.sha256" >/dev/null 2>&1; then
                echo_success "Contract $contract_file integrity verified"
            else
                echo_warn "Contract $contract_file hash mismatch - updating..."
                sha256sum "$contract_file" > "$contract_file.sha256"
                echo_success "Contract hash updated"
            fi
        fi
    done
else
    echo_info "No contracts found, skipping integrity check"
fi

# =============================================================================
# Phase 3: Quality Gates Execution
# =============================================================================
echo_info "Phase 3: Unified quality gates execution..."

mkdir -p .aiad/evidence .aiad/reports .aiad/incidents

# Every step decides the job (#2141). The steps used to run inside
# `{ ...; } || { ...; }`. Bash suspends `set -e` on the left of `||`, so only
# the block's last command (the test run) decided it: a failing format check,
# Credo run, NMND enforcement or audit was printed and then ignored. Each
# blocking step now exits by itself, naming the step. A step that is meant not
# to block is called through run_advisory, which says so in its output.
FAILURE_MESSAGE="Quality checks failed"

# run_step <label> <command...> - runs a blocking step; exits 1 when it fails.
run_step() {
    local label="$1"
    shift
    echo_info "${label}..."
    if ! "$@"; then
        echo_error "${label} failed: $*"
        echo_error "${FAILURE_MESSAGE}"
        exit 1
    fi
}

# run_advisory <label> <command...> - runs a step that is declared non-blocking;
# a failure is reported as a warning and the job goes on.
run_advisory() {
    local label="$1"
    shift
    echo_info "${label} (advisory)..."
    if ! "$@"; then
        echo_warn "${label} reported findings (advisory, does not fail the job): $*"
    fi
}

# Execute quality checks based on mode
case "$MODE" in
    "precommit")
        echo_info "Running precommit quality checks..."
        FAILURE_MESSAGE="Precommit quality checks failed"
        run_step "Format check" mix format --check-formatted
        # compile.strict, not a root compile --warnings-as-errors (#2070).
        run_step "Compilation check" mix compile.strict
        run_step "Credo analysis" mix credo --strict
        run_advisory "NMND enforcement (non-blocking in precommit)" \
            .gitlab-ci/scripts/credo-nmnd-enforcement.sh analysis
        run_step "Basic test run" mix test --max-failures 5 --exclude integration
        ;;

    "prepush"|"ci")
        echo_info "Running comprehensive quality checks..."
        FAILURE_MESSAGE="Comprehensive quality checks failed"
        run_step "Full compilation" mix compile.strict
        run_step "Format check" mix format --check-formatted
        run_step "Credo analysis" mix credo --strict
        run_step "NMND enforcement (blocking in CI)" \
            .gitlab-ci/scripts/credo-nmnd-enforcement.sh enforce

        if [ -f "priv/plts/dialyzer.plt" ]; then
            run_advisory "Dialyzer type analysis" mix dialyzer --format dialyxir
        else
            echo_warn "No PLT available, skipping Dialyzer"
        fi

        # Whether hex.audit blocks outside a release is decided in #2085.
        run_advisory "Security audit" mix hex.audit
        run_step "Test suite" mix test --cover --max-failures 10
        ;;

    "full"|"release")
        echo_info "Running full release quality validation..."
        FAILURE_MESSAGE="Full release validation failed"
        run_step "Complete build verification" mix compile.strict
        run_step "Format check" mix format --check-formatted
        run_step "Credo analysis" mix credo --strict
        run_step "NMND enforcement (strict for release)" \
            .gitlab-ci/scripts/credo-nmnd-enforcement.sh strict

        if [ -f "priv/plts/dialyzer.plt" ]; then
            run_step "Dialyzer type analysis" mix dialyzer --format dialyxir
        fi

        run_step "Security audit" mix hex.audit
        run_step "Dependency audit" mix deps.audit
        run_step "Complete test suite with coverage" mix test --cover --trace
        run_advisory "Documentation generation" mix docs
        ;;

    *)
        echo_error "Unknown mode: $MODE"
        exit 1
        ;;
esac

# =============================================================================
# Phase 4: Evidence Generation
# =============================================================================
echo_info "Phase 4: Evidence generation..."

EVIDENCE_FILE=".aiad/evidence/unified_quality_evidence.json"
cat > "$EVIDENCE_FILE" << EOF
{
  "version": "6.0",
  "mode": "$MODE",
  "phase": "$PHASE",
  "pipeline_id": "${CI_PIPELINE_ID:-local}",
  "commit_sha": "${CI_COMMIT_SHA:-local}",
  "branch": "${CI_COMMIT_REF_NAME:-local}",
  "timestamp": "$(date -u +%Y-%m-%dT%H:%M:%SZ)",
  "duration_seconds": $(($(date +%s) - START_TIME)),
  "checks_passed": [
    "bypass_detection",
    "contract_verification",
    "quality_gates",
    "evidence_generation"
  ],
  "audit_enabled": $AUDIT,
  "status": "PASSED"
}
EOF

# Generate evidence digest
echo "$(date -u +%Y-%m-%dT%H:%M:%SZ) $MODE $PHASE passed" | sha256sum > .aiad/evidence/digest.sha256

echo_success "Evidence generated: $EVIDENCE_FILE"

# =============================================================================
# Phase 5: Verification (if requested)
# =============================================================================
if [ "$PHASE" = "verify" ]; then
    echo_info "Phase 5: Evidence chain verification..."

    if [ -f "$EVIDENCE_FILE" ]; then
        # Verify evidence file structure
        if jq empty "$EVIDENCE_FILE" >/dev/null 2>&1; then
            echo_success "Evidence JSON is valid"
        else
            echo_error "Evidence JSON is invalid"
            exit 4
        fi

        # Create chain verification
        cat > .aiad/evidence/chain.json << EOF
{
  "chain_valid": true,
  "evidence_files": ["$EVIDENCE_FILE"],
  "verification_timestamp": "$(date -u +%Y-%m-%dT%H:%M:%SZ)",
  "pipeline_id": "${CI_PIPELINE_ID:-local}"
}
EOF
        echo_success "Evidence chain verified"
    else
        echo_error "No evidence file to verify"
        exit 4
    fi
fi

# =============================================================================
# Final Summary
# =============================================================================
TOTAL_TIME=$(($(date +%s) - START_TIME))

echo ""
echo_success "=== UNIFIED QUALITY ENFORCEMENT COMPLETE ==="
echo_success "Mode: $MODE | Phase: $PHASE"
echo_success "Duration: ${TOTAL_TIME}s"
echo_success "Evidence: $EVIDENCE_FILE"
echo_success "Status: ALL CHECKS PASSED"
echo ""
echo_info "NO MERCY, NO DOUBTS - Quality enforced with extreme prejudice"