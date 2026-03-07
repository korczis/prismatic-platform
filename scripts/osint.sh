#!/usr/bin/env bash
set -euo pipefail
# ===============================================================================
# osint.sh - Unified OSINT Control Center
# ===============================================================================
#
# Central orchestrator for all OSINT operations and intelligence gathering.
# Part of the Scripts Mycelial Network - OSINT CLUSTER.
#
# Usage:
#   ./scripts/osint.sh                      # Show help
#   ./scripts/osint.sh bootstrap            # Bootstrap OSINT tools
#   ./scripts/osint.sh test                 # Run OSINT E2E tests
#   ./scripts/osint.sh deploy               # Deploy intelligence systems
#   ./scripts/osint.sh hawkeye [cmd]        # Hawkeye operations
#   ./scripts/osint.sh status               # Show OSINT status
#
# Version: 1.0.0
# Mycelial Cluster: OSINT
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
# Help
# -------------------------------------------------------------------------------

show_help() {
  cat << 'EOF'
================================================================================
  OSINT.SH - Unified OSINT Control Center
================================================================================

MYCELIAL CLUSTER: OSINT
PATTERN: orchestrator-dispatch

COMMANDS:
  bootstrap             Bootstrap OSINT tools and providers
  test                  Run OSINT E2E tests
  deploy                Deploy intelligence systems
  status                Show OSINT system status

HAWKEYE COMMANDS:
  hawkeye dev           Start Hawkeye development server
  hawkeye test          Run Hawkeye tests
  hawkeye smoke         Run Hawkeye smoke tests
  hawkeye reset         Reset Hawkeye database
  hawkeye verify        Verify Hawkeye installation
  hawkeye help          Show Hawkeye help

OPTIONS:
  -v, --verbose         Show detailed output
  -q, --quiet           Show only errors
  --dry-run             Show what would be done
  -h, --help            Show this help

MEMBER SCRIPTS:
  bootstrap_osint_tools.sh      OSINT tools bootstrap (20k LOC)
  test-osint-e2e.sh             OSINT E2E testing
  deploy_real_intelligence.sh   Intelligence deployment

  Hawkeye Scripts (scripts/hawkeye/):
    dev.sh                      Development server
    test.sh                     Test runner
    smoke.sh                    Smoke tests
    smoke-4001.sh               Port 4001 smoke tests
    reset.sh                    Database reset
    verify.sh                   Installation verification
    help.sh                     Help information
    setup-aliases.sh            Shell aliases

OSINT CAPABILITIES:
  - 250+ OSINT providers
  - Email intelligence
  - Domain analysis
  - Social media reconnaissance
  - Google hacking patterns
  - Dark web monitoring
  - Threat intelligence feeds

EXAMPLES:
  # Bootstrap all OSINT tools
  ./scripts/osint.sh bootstrap

  # Run OSINT tests
  ./scripts/osint.sh test

  # Start Hawkeye development server
  ./scripts/osint.sh hawkeye dev

  # Run Hawkeye smoke tests
  ./scripts/osint.sh hawkeye smoke

EXIT CODES:
  0  Operation successful
  1  Operation failed

EOF
  exit 0
}

# -------------------------------------------------------------------------------
# Output Helpers
# -------------------------------------------------------------------------------

VERBOSE=false
QUIET=false
DRY_RUN=false

log_osint() {
  $QUIET && return
  echo -e "${CYAN}[OSINT]${NC} $1"
}

log_pass() {
  echo -e "${GREEN}[DONE]${NC} $1"
}

log_fail() {
  echo -e "${RED}[FAIL]${NC} $1" >&2
}

log_warn() {
  echo -e "${YELLOW}[WARN]${NC} $1" >&2
}

print_header() {
  $QUIET && return
  echo ""
  echo -e "${BOLD}${CYAN}===============================================================================${NC}"
  echo -e "${BOLD}${CYAN}  $1${NC}"
  echo -e "${BOLD}${CYAN}===============================================================================${NC}"
  echo ""
}

# -------------------------------------------------------------------------------
# OSINT Functions
# -------------------------------------------------------------------------------

osint_bootstrap() {
  print_header "BOOTSTRAPPING OSINT TOOLS"

  if [[ -f "$SCRIPT_DIR/bootstrap_osint_tools.sh" ]]; then
    log_osint "Running OSINT bootstrap (this may take a while)..."
    if $DRY_RUN; then
      echo "  Would run: $SCRIPT_DIR/bootstrap_osint_tools.sh"
    else
      "$SCRIPT_DIR/bootstrap_osint_tools.sh"
    fi
    log_pass "OSINT tools bootstrapped"
  else
    log_fail "bootstrap_osint_tools.sh not found"
    return 1
  fi
}

osint_test() {
  print_header "OSINT E2E TESTING"

  if [[ -f "$SCRIPT_DIR/test-osint-e2e.sh" ]]; then
    log_osint "Running OSINT E2E tests..."
    if $DRY_RUN; then
      echo "  Would run: $SCRIPT_DIR/test-osint-e2e.sh"
    else
      "$SCRIPT_DIR/test-osint-e2e.sh"
    fi
  else
    # Fallback to mix tests
    log_osint "Running OSINT module tests..."
    if $DRY_RUN; then
      echo "  Would run: mix test apps/prismatic_osint*/test/"
    else
      mix test apps/prismatic_osint*/test/ --trace
    fi
  fi
}

osint_deploy() {
  print_header "DEPLOYING INTELLIGENCE SYSTEMS"

  if [[ -f "$SCRIPT_DIR/deploy_real_intelligence.sh" ]]; then
    log_osint "Deploying real intelligence systems..."
    if $DRY_RUN; then
      echo "  Would run: $SCRIPT_DIR/deploy_real_intelligence.sh"
    else
      "$SCRIPT_DIR/deploy_real_intelligence.sh"
    fi
    log_pass "Intelligence systems deployed"
  else
    log_warn "deploy_real_intelligence.sh not found"
    log_osint "Deploying via standard deployment..."
    if [[ -f "$SCRIPT_DIR/deploy.sh" ]]; then
      "$SCRIPT_DIR/deploy.sh" staging
    fi
  fi
}

osint_status() {
  print_header "OSINT SYSTEM STATUS"

  echo -e "  ${BOLD}OSINT Applications:${NC}"

  # Check for OSINT apps
  local osint_apps
  osint_apps=$(find apps/ -maxdepth 1 -type d -name "*osint*" 2>/dev/null | wc -l | tr -d ' ')
  echo -e "    OSINT apps: ${CYAN}$osint_apps${NC}"

  # Check for providers
  local provider_count=0
  if [[ -d "apps/prismatic_osint_core/lib/prismatic_osint_core/providers" ]]; then
    provider_count=$(find apps/prismatic_osint_core/lib/prismatic_osint_core/providers -name "*.ex" 2>/dev/null | wc -l | tr -d ' ')
  fi
  echo -e "    Providers: ${CYAN}$provider_count${NC}"

  echo ""
  echo -e "  ${BOLD}Hawkeye Status:${NC}"

  # Check Hawkeye
  if [[ -d "apps/prismatic_hawkeye" ]]; then
    echo -e "    ${GREEN}+${NC} Hawkeye application exists"

    # Check if running
    if curl -sf "http://localhost:4001/health" &>/dev/null; then
      echo -e "    ${GREEN}+${NC} Hawkeye server running (port 4001)"
    else
      echo -e "    ${YELLOW}-${NC} Hawkeye server not running"
    fi
  else
    echo -e "    ${RED}x${NC} Hawkeye not installed"
  fi

  echo ""
  echo -e "  ${BOLD}Scripts Available:${NC}"

  local scripts=(
    "bootstrap_osint_tools.sh"
    "test-osint-e2e.sh"
    "deploy_real_intelligence.sh"
  )

  for script in "${scripts[@]}"; do
    if [[ -f "$SCRIPT_DIR/$script" ]]; then
      echo -e "    ${GREEN}+${NC} $script"
    else
      echo -e "    ${RED}x${NC} $script"
    fi
  done

  echo ""
  echo -e "  ${BOLD}Hawkeye Scripts:${NC}"

  if [[ -d "$SCRIPT_DIR/hawkeye" ]]; then
    for script in "$SCRIPT_DIR/hawkeye"/*.sh; do
      if [[ -f "$script" ]]; then
        echo -e "    ${GREEN}+${NC} hawkeye/$(basename "$script")"
      fi
    done
  else
    echo -e "    ${YELLOW}-${NC} No Hawkeye scripts directory"
  fi

  echo ""
}

# -------------------------------------------------------------------------------
# Hawkeye Functions
# -------------------------------------------------------------------------------

hawkeye_dispatch() {
  local cmd="${1:-help}"
  shift || true
  local hawkeye_dir="$SCRIPT_DIR/hawkeye"

  case "$cmd" in
    dev)
      if [[ -f "$hawkeye_dir/dev.sh" ]]; then
        "$hawkeye_dir/dev.sh" "$@"
      else
        log_osint "Starting Hawkeye development server..."
        PORT=4001 mix phx.server --open
      fi
      ;;
    test)
      if [[ -f "$hawkeye_dir/test.sh" ]]; then
        "$hawkeye_dir/test.sh" "$@"
      else
        mix test apps/prismatic_hawkeye/test/
      fi
      ;;
    smoke)
      if [[ -f "$hawkeye_dir/smoke.sh" ]]; then
        "$hawkeye_dir/smoke.sh" "$@"
      elif [[ -f "$hawkeye_dir/smoke-4001.sh" ]]; then
        "$hawkeye_dir/smoke-4001.sh" "$@"
      else
        log_osint "Running basic smoke test..."
        curl -sf "http://localhost:4001/health" && echo "Hawkeye OK"
      fi
      ;;
    reset)
      if [[ -f "$hawkeye_dir/reset.sh" ]]; then
        "$hawkeye_dir/reset.sh" "$@"
      else
        log_osint "Resetting Hawkeye database..."
        mix ecto.reset --repo PrismaticHawkeye.Repo
      fi
      ;;
    verify)
      if [[ -f "$hawkeye_dir/verify.sh" ]]; then
        "$hawkeye_dir/verify.sh" "$@"
      else
        log_osint "Verifying Hawkeye installation..."
        [[ -d "apps/prismatic_hawkeye" ]] && echo "Hawkeye app exists"
        mix compile --app prismatic_hawkeye
      fi
      ;;
    help|--help|-h)
      if [[ -f "$hawkeye_dir/help.sh" ]]; then
        "$hawkeye_dir/help.sh"
      else
        echo "Hawkeye Commands:"
        echo "  dev     - Start development server"
        echo "  test    - Run tests"
        echo "  smoke   - Run smoke tests"
        echo "  reset   - Reset database"
        echo "  verify  - Verify installation"
        echo "  help    - Show this help"
      fi
      ;;
    *)
      # Try to run the script directly
      if [[ -f "$hawkeye_dir/${cmd}.sh" ]]; then
        "$hawkeye_dir/${cmd}.sh" "$@"
      else
        log_fail "Unknown Hawkeye command: $cmd"
        return 1
      fi
      ;;
  esac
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
    --dry-run) DRY_RUN=true; shift ;;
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
    bootstrap|boot|b)
      osint_bootstrap
      ;;
    test|t)
      osint_test
      ;;
    deploy|d)
      osint_deploy
      ;;
    status|st|s)
      osint_status
      ;;
    hawkeye|hawk|h)
      hawkeye_dispatch "${ARGS[@]}"
      ;;
    help|-h|--help)
      show_help
      ;;
    *)
      echo "Unknown command: $CMD" >&2
      echo "Use --help for usage"
      exit 1
      ;;
  esac
}

main
