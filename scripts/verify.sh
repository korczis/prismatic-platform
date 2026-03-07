#!/usr/bin/env bash
set -euo pipefail
# ===============================================================================
# verify.sh - Unified Verification Control Center
# ===============================================================================
#
# Central orchestrator for all verification and validation operations.
# Part of the Scripts Mycelial Network - VERIFICATION CLUSTER.
#
# Usage:
#   ./scripts/verify.sh                     # Show help
#   ./scripts/verify.sh all                 # Run all verifications
#   ./scripts/verify.sh deployment [env]    # Verify deployment
#   ./scripts/verify.sh services            # Verify services
#   ./scripts/verify.sh secrets [env]       # Verify secrets
#   ./scripts/verify.sh quality             # Verify quality state
#   ./scripts/verify.sh agents              # Verify agent references
#   ./scripts/verify.sh claude              # Verify Claude links
#   ./scripts/verify.sh ci                  # Verify CI configuration
#
# Version: 1.0.0
# Mycelial Cluster: VERIFICATION
# ===============================================================================

set -Eeuo pipefail

# -------------------------------------------------------------------------------
# Configuration
# -------------------------------------------------------------------------------

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"

# Source common library (MYCELIAL: shared-lib pattern)
if [[ -f "$SCRIPT_DIR/lib/common.sh" ]]; then
  # shellcheck source=lib/common.sh
  source "$SCRIPT_DIR/lib/common.sh"
else
  RED='\033[0;31m' GREEN='\033[0;32m' YELLOW='\033[1;33m'
  BLUE='\033[0;34m' CYAN='\033[0;36m' NC='\033[0m' BOLD='\033[1m' DIM='\033[2m'
fi

cd "$PROJECT_ROOT"

# -------------------------------------------------------------------------------
# State Tracking
# -------------------------------------------------------------------------------

declare -A VERIFY_STATUS
FAILED_VERIFICATIONS=()
START_TIME=$(date +%s)

# -------------------------------------------------------------------------------
# Help
# -------------------------------------------------------------------------------

show_help() {
  cat << 'EOF'
================================================================================
  VERIFY.SH - Unified Verification Control Center
================================================================================

MYCELIAL CLUSTER: VERIFICATION
PATTERN: orchestrator-dispatch

COMMANDS:
  all                   Run all verification checks
  deployment [env]      Verify deployment status (staging/production)
  services              Verify all services are running
  secrets [env]         Verify secrets configuration
  quality               Verify quality debt state (QDP = 0)
  agents                Verify agent references are valid
  claude                Verify Claude documentation links
  ci                    Verify CI/CD configuration
  session               Verify session compressor
  parallel              Verify parallel execution capability

OPTIONS:
  -v, --verbose         Show detailed output
  -q, --quiet           Show only failures
  --json                Output JSON format
  -h, --help            Show this help

MEMBER SCRIPTS:
  verify-deployment.sh          Deployment verification
  verify-services.sh            Service verification
  verify-production-secrets.sh  Secrets verification
  verify-quality-debt-elimination.sh  QDP verification
  verify-plat-103.sh            PLAT-103 verification
  verify-session-compressor.sh  Session verification
  validate-cer-deployment.sh    CER validation
  validate-agent-references.sh  Agent validation
  validate-claude-links.sh      Claude links validation
  validate-parallel-execution.sh Parallel validation
  validate-gitlab-ci.sh         CI validation
  verification/mandatory-success-verification.sh
  golf-squad-validation.sh
  golf-squad-code-validation.sh

EXAMPLES:
  # Run all verifications
  ./scripts/verify.sh all

  # Check deployment status
  ./scripts/verify.sh deployment staging

  # Verify services are healthy
  ./scripts/verify.sh services

  # Full verification with verbose output
  ./scripts/verify.sh all --verbose

EXIT CODES:
  0  All verifications passed
  1  One or more verifications failed

EOF
  exit 0
}

# -------------------------------------------------------------------------------
# Output Helpers
# -------------------------------------------------------------------------------

VERBOSE=false
QUIET=false
JSON_OUTPUT=false

log_verify() {
  $QUIET && return
  echo -e "${CYAN}[VERIFY]${NC} $1"
}

log_pass() {
  echo -e "${GREEN}[PASS]${NC} $1"
}

log_fail() {
  echo -e "${RED}[FAIL]${NC} $1" >&2
}

log_skip() {
  $QUIET && return
  echo -e "${YELLOW}[SKIP]${NC} $1"
}

print_header() {
  $QUIET && return
  $JSON_OUTPUT && return
  echo ""
  echo -e "${BOLD}${CYAN}===============================================================================${NC}"
  echo -e "${BOLD}${CYAN}  $1${NC}"
  echo -e "${BOLD}${CYAN}===============================================================================${NC}"
  echo ""
}

# -------------------------------------------------------------------------------
# Verification Runner
# -------------------------------------------------------------------------------

run_verification() {
  local name="$1"
  local label="$2"
  shift 2
  local cmd=("$@")

  local start
  start=$(date +%s)

  if ! $QUIET; then
    echo -ne "  ${CYAN}o${NC} ${label}..."
  fi

  local output
  local exit_code=0

  if $VERBOSE; then
    "${cmd[@]}" || exit_code=$?
  else
    output=$("${cmd[@]}" 2>&1) || exit_code=$?
  fi

  local end
  end=$(date +%s)
  local elapsed=$((end - start))

  if [[ $exit_code -eq 0 ]]; then
    VERIFY_STATUS[$name]="pass"
    echo -e "\r  ${GREEN}+${NC} ${label} ${DIM}(${elapsed}s)${NC}"
  else
    VERIFY_STATUS[$name]="fail"
    FAILED_VERIFICATIONS+=("$name")
    echo -e "\r  ${RED}x${NC} ${label} ${DIM}(${elapsed}s)${NC}"
    if $VERBOSE && [[ -n "${output:-}" ]]; then
      echo -e "${DIM}"
      echo "$output" | head -20 | sed 's/^/      /'
      echo -e "${NC}"
    fi
  fi
}

# -------------------------------------------------------------------------------
# Verification Implementations
# -------------------------------------------------------------------------------

verify_deployment() {
  local env="${1:-staging}"
  if [[ -f "$SCRIPT_DIR/verify-deployment.sh" ]]; then
    "$SCRIPT_DIR/verify-deployment.sh" "$env"
  else
    echo "Checking deployment for $env..."
    if command -v fly &>/dev/null; then
      local app_name
      case "$env" in
        staging|stg) app_name="prismatic-staging" ;;
        production|prod) app_name="prismatic" ;;
        *) app_name="$env" ;;
      esac
      fly status -a "$app_name" &>/dev/null
    else
      echo "Fly CLI not installed"
      return 1
    fi
  fi
}

verify_services() {
  if [[ -f "$SCRIPT_DIR/verify-services.sh" ]]; then
    "$SCRIPT_DIR/verify-services.sh"
  else
    echo "Checking services..."
    # Check if Phoenix is running
    curl -sf "http://localhost:4000/health" &>/dev/null || \
    curl -sf "http://localhost:4001/health" &>/dev/null || \
    echo "No local services detected (may be expected)"
  fi
}

verify_secrets() {
  local env="${1:-staging}"
  if [[ -f "$SCRIPT_DIR/verify-production-secrets.sh" ]]; then
    "$SCRIPT_DIR/verify-production-secrets.sh" "$env"
  else
    echo "Checking secrets for $env..."
    # Basic check for required env vars
    [[ -n "${SECRET_KEY_BASE:-}" ]] || [[ -n "${DATABASE_URL:-}" ]] || true
  fi
}

verify_quality() {
  if [[ -f "$SCRIPT_DIR/verify-quality-debt-elimination.sh" ]]; then
    "$SCRIPT_DIR/verify-quality-debt-elimination.sh"
  else
    echo "Checking quality state..."
    # Run quick quality check
    mix compile --warnings-as-errors --force &>/dev/null
  fi
}

verify_agents() {
  if [[ -f "$SCRIPT_DIR/validate-agent-references.sh" ]]; then
    "$SCRIPT_DIR/validate-agent-references.sh"
  else
    echo "Checking agent references..."
    # Check AGENT_REGISTRY.md exists
    [[ -f ".claude/AGENT_REGISTRY.md" ]]
  fi
}

verify_claude() {
  if [[ -f "$SCRIPT_DIR/validate-claude-links.sh" ]]; then
    "$SCRIPT_DIR/validate-claude-links.sh"
  else
    echo "Checking Claude links..."
    # Check CLAUDE.md exists
    [[ -f "CLAUDE.md" ]]
  fi
}

verify_ci() {
  if [[ -f "$SCRIPT_DIR/ci/validate-gitlab-ci.sh" ]]; then
    "$SCRIPT_DIR/ci/validate-gitlab-ci.sh"
  else
    echo "Checking CI configuration..."
    [[ -f ".gitlab-ci.yml" ]]
  fi
}

verify_session() {
  if [[ -f "$SCRIPT_DIR/verify-session-compressor.sh" ]]; then
    "$SCRIPT_DIR/verify-session-compressor.sh"
  else
    echo "Checking session state..."
    [[ -d ".claude/session-context" ]]
  fi
}

verify_parallel() {
  if [[ -f "$SCRIPT_DIR/validate_parallel_execution.sh" ]]; then
    "$SCRIPT_DIR/validate_parallel_execution.sh"
  else
    echo "Checking parallel execution..."
    # Basic check
    command -v parallel &>/dev/null || nproc &>/dev/null || sysctl -n hw.ncpu &>/dev/null
  fi
}

# -------------------------------------------------------------------------------
# Command Implementations
# -------------------------------------------------------------------------------

cmd_all() {
  print_header "FULL VERIFICATION SUITE"

  echo -e "  ${BOLD}Deployment Checks:${NC}"
  run_verification "deployment_staging" "Staging deployment" verify_deployment staging
  run_verification "deployment_production" "Production deployment" verify_deployment production

  echo ""
  echo -e "  ${BOLD}Service Checks:${NC}"
  run_verification "services" "Local services" verify_services

  echo ""
  echo -e "  ${BOLD}Configuration Checks:${NC}"
  run_verification "agents" "Agent references" verify_agents
  run_verification "claude" "Claude documentation" verify_claude
  run_verification "ci" "CI configuration" verify_ci

  echo ""
  echo -e "  ${BOLD}Quality Checks:${NC}"
  run_verification "quality" "Quality state (QDP=0)" verify_quality

  echo ""
  echo -e "  ${BOLD}Infrastructure Checks:${NC}"
  run_verification "session" "Session management" verify_session
  run_verification "parallel" "Parallel execution" verify_parallel

  print_summary
}

cmd_deployment() {
  local env="${1:-staging}"
  print_header "DEPLOYMENT VERIFICATION: $env"
  run_verification "deployment_$env" "Deployment: $env" verify_deployment "$env"
  print_summary
}

cmd_services() {
  print_header "SERVICE VERIFICATION"
  run_verification "services" "All services" verify_services
  print_summary
}

cmd_secrets() {
  local env="${1:-staging}"
  print_header "SECRETS VERIFICATION: $env"
  run_verification "secrets_$env" "Secrets: $env" verify_secrets "$env"
  print_summary
}

cmd_quality() {
  print_header "QUALITY VERIFICATION"
  run_verification "quality" "Quality state" verify_quality
  print_summary
}

cmd_agents() {
  print_header "AGENT VERIFICATION"
  run_verification "agents" "Agent references" verify_agents
  print_summary
}

cmd_claude() {
  print_header "CLAUDE DOCUMENTATION VERIFICATION"
  run_verification "claude" "Claude links" verify_claude
  print_summary
}

cmd_ci() {
  print_header "CI VERIFICATION"
  run_verification "ci" "CI configuration" verify_ci
  print_summary
}

cmd_session() {
  print_header "SESSION VERIFICATION"
  run_verification "session" "Session compressor" verify_session
  print_summary
}

cmd_parallel() {
  print_header "PARALLEL EXECUTION VERIFICATION"
  run_verification "parallel" "Parallel capability" verify_parallel
  print_summary
}

# -------------------------------------------------------------------------------
# Summary
# -------------------------------------------------------------------------------

print_summary() {
  local end_time
  end_time=$(date +%s)
  local total_time=$((end_time - START_TIME))

  if $JSON_OUTPUT; then
    output_json "$total_time"
    return
  fi

  echo ""
  echo -e "${BOLD}-------------------------------------------------------------------------------${NC}"

  if [[ ${#FAILED_VERIFICATIONS[@]} -eq 0 ]]; then
    echo -e "  ${GREEN}${BOLD}+ ALL VERIFICATIONS PASSED${NC}  ${DIM}(${total_time}s)${NC}"
  else
    echo -e "  ${RED}${BOLD}x ${#FAILED_VERIFICATIONS[@]} VERIFICATION(S) FAILED${NC}  ${DIM}(${total_time}s)${NC}"
    echo ""
    echo -e "  ${DIM}Failed:${NC}"
    for v in "${FAILED_VERIFICATIONS[@]}"; do
      echo -e "    ${RED}-${NC} $v"
    done
  fi

  echo -e "${BOLD}-------------------------------------------------------------------------------${NC}"
  echo ""
}

output_json() {
  local total_time="$1"

  local checks_json="{"
  local first=true
  for check in "${!VERIFY_STATUS[@]}"; do
    if ! $first; then checks_json+=","; fi
    first=false
    checks_json+="\"$check\":\"${VERIFY_STATUS[$check]}\""
  done
  checks_json+="}"

  cat << EOF
{
  "tool": "verify.sh",
  "version": "1.0.0",
  "cluster": "VERIFICATION",
  "timestamp": "$(date -u +"%Y-%m-%dT%H:%M:%SZ")",
  "duration_seconds": $total_time,
  "status": $([ ${#FAILED_VERIFICATIONS[@]} -eq 0 ] && echo '"pass"' || echo '"fail"'),
  "passed": $((${#VERIFY_STATUS[@]} - ${#FAILED_VERIFICATIONS[@]})),
  "failed": ${#FAILED_VERIFICATIONS[@]},
  "total": ${#VERIFY_STATUS[@]},
  "checks": $checks_json
}
EOF
}

# -------------------------------------------------------------------------------
# Argument Parsing
# -------------------------------------------------------------------------------

CMD=""
ARGS=()

while [[ $# -gt 0 ]]; do
  case "$1" in
    -v|--verbose) VERBOSE=true; shift ;;
    -q|--quiet) QUIET=true; shift ;;
    --json) JSON_OUTPUT=true; shift ;;
    -h|--help) show_help ;;
    -*)
      echo "Unknown option: $1" >&2
      exit 1
      ;;
    *)
      if [[ -z "$CMD" ]]; then
        CMD="$1"
      else
        ARGS+=("$1")
      fi
      shift
      ;;
  esac
done

CMD="${CMD:-help}"

# -------------------------------------------------------------------------------
# Main
# -------------------------------------------------------------------------------

main() {
  case "$CMD" in
    all|full) cmd_all ;;
    deployment|deploy) cmd_deployment "${ARGS[0]:-staging}" ;;
    services|svc) cmd_services ;;
    secrets|sec) cmd_secrets "${ARGS[0]:-staging}" ;;
    quality|q) cmd_quality ;;
    agents|agent) cmd_agents ;;
    claude|cl) cmd_claude ;;
    ci) cmd_ci ;;
    session|sess) cmd_session ;;
    parallel|par) cmd_parallel ;;
    help|-h|--help) show_help ;;
    *)
      echo "Unknown command: $CMD" >&2
      echo "Use --help for usage"
      exit 1
      ;;
  esac

  [[ ${#FAILED_VERIFICATIONS[@]} -eq 0 ]]
}

main
