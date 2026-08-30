#!/usr/bin/env bash
set -euo pipefail
# ===============================================================================
# setup.sh - Unified Setup Control Center
# ===============================================================================
#
# Central orchestrator for all setup, initialization, and configuration operations.
# Part of the Scripts Mycelial Network - SETUP CLUSTER.
#
# Usage:
#   ./scripts/setup.sh                      # Show help
#   ./scripts/setup.sh all                  # Full environment setup
#   ./scripts/setup.sh dev                  # Development environment setup
#   ./scripts/setup.sh services             # Start all services
#   ./scripts/setup.sh mcp                  # Setup MCP servers
#   ./scripts/setup.sh fly                  # Setup Fly.io deployment
#   ./scripts/setup.sh hooks                # Setup git hooks
#   ./scripts/setup.sh quality              # Setup quality gates
#
# Version: 1.0.0
# Mycelial Cluster: SETUP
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
  SETUP.SH - Unified Setup Control Center
================================================================================

MYCELIAL CLUSTER: SETUP
PATTERN: orchestrator-dispatch

COMMANDS:
  all                   Full environment setup (everything)
  dev                   Development environment setup
  test                  Test environment setup
  services              Start all required services
  deps                  Install/update dependencies
  mcp                   Setup MCP servers
  fly                   Setup Fly.io deployment
  hooks                 Setup git hooks (via enforce.sh)
  quality               Setup quality gates
  osint                 Setup OSINT tools
  db                    Setup databases

SERVICE COMMANDS:
  start                 Start all services
  stop                  Stop all services
  restart               Restart all services
  status                Show service status

OPTIONS:
  --skip-deps           Skip dependency installation
  --skip-services       Skip service startup
  --force               Force setup even if already done
  -v, --verbose         Show detailed output
  -q, --quiet           Show only errors
  --dry-run             Show what would be done
  -h, --help            Show this help

MEMBER SCRIPTS:
  Setup Scripts:
    setup-mcp-servers.sh          MCP server setup
    setup-quality-gates.sh        Quality gates setup
    setup-fly-deployment.sh       Fly deployment setup
    setup-hbfs.sh                 HBFS setup
    setup-hooks.sh                Hooks setup
    setup_deployment_quality_gates.sh  Deployment gates

  Bootstrap Scripts:
    bootstrap_osint_tools.sh      OSINT tools bootstrap

  Service Scripts:
    start-services.sh             Service startup
    start-burn-in.sh              Burn-in startup
    start-node1.sh                Node 1 startup
    start-node2.sh                Node 2 startup
    start-node3.sh                Node 3 startup
    service-management.sh         Service management
    nomad-services.sh             Nomad services

  Secret Scripts:
    generate-staging-secrets.sh   Generate staging secrets

EXAMPLES:
  # Full development setup
  ./scripts/setup.sh all

  # Quick dev setup
  ./scripts/setup.sh dev

  # Start services only
  ./scripts/setup.sh services

  # Setup MCP servers
  ./scripts/setup.sh mcp

  # Setup with verbose output
  ./scripts/setup.sh all --verbose

PREREQUISITES:
  - Elixir 1.19+ / OTP 27+
  - PostgreSQL 15+
  - Node.js 20+ (for assets)
  - Colima + Docker CLI (for containerized services): brew install colima docker docker-compose

EOF
  exit 0
}

# -------------------------------------------------------------------------------
# Output Helpers
# -------------------------------------------------------------------------------

VERBOSE=false
QUIET=false
DRY_RUN=false
FORCE=false
SKIP_DEPS=false
SKIP_SERVICES=false

log_setup() {
  $QUIET && return
  echo -e "${CYAN}[SETUP]${NC} $1"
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

log_skip() {
  $QUIET && return
  echo -e "${YELLOW}[SKIP]${NC} $1"
}

print_header() {
  $QUIET && return
  echo ""
  echo -e "${BOLD}${CYAN}===============================================================================${NC}"
  echo -e "${BOLD}${CYAN}  $1${NC}"
  echo -e "${BOLD}${CYAN}===============================================================================${NC}"
  echo ""
}

run_step() {
  local name="$1"
  local cmd="$2"

  log_setup "$name..."

  if $DRY_RUN; then
    echo "  Would run: $cmd"
    return 0
  fi

  if $VERBOSE; then
    eval "$cmd"
  else
    eval "$cmd" &>/dev/null
  fi

  local exit_code=$?
  if [[ $exit_code -eq 0 ]]; then
    log_pass "$name"
  else
    log_fail "$name"
    return $exit_code
  fi
}

# -------------------------------------------------------------------------------
# Setup Functions
# -------------------------------------------------------------------------------

setup_deps() {
  if $SKIP_DEPS; then
    log_skip "Dependencies (--skip-deps)"
    return 0
  fi

  log_setup "Installing dependencies..."

  # Elixir deps
  run_step "Fetching Elixir dependencies" "mix deps.get"

  # Compile
  run_step "Compiling project" "mix compile"

  # Node deps (if applicable)
  if [[ -f "assets/package.json" ]]; then
    run_step "Installing Node dependencies" "cd assets && npm install && cd .."
  fi

  log_pass "Dependencies installed"
}

setup_database() {
  log_setup "Setting up database..."

  # Create and migrate
  run_step "Creating database" "mix ecto.create 2>/dev/null || true"
  run_step "Running migrations" "mix ecto.migrate"

  log_pass "Database ready"
}

setup_services() {
  if $SKIP_SERVICES; then
    log_skip "Services (--skip-services)"
    return 0
  fi

  log_setup "Starting services..."

  if [[ -f "$SCRIPT_DIR/start-services.sh" ]]; then
    "$SCRIPT_DIR/start-services.sh"
  elif command -v docker-compose &>/dev/null && [[ -f "docker-compose.yml" ]]; then
    command -v ensure_colima &>/dev/null && ensure_colima
    run_step "Starting Docker services" "docker-compose up -d"
  else
    log_warn "No service startup script found"
  fi
}

setup_mcp() {
  log_setup "Setting up MCP servers..."

  if [[ -f "$SCRIPT_DIR/setup-mcp-servers.sh" ]]; then
    if $DRY_RUN; then
      echo "  Would run: $SCRIPT_DIR/setup-mcp-servers.sh"
    else
      "$SCRIPT_DIR/setup-mcp-servers.sh"
    fi
    log_pass "MCP servers configured"
  else
    log_warn "setup-mcp-servers.sh not found"
  fi
}

setup_fly() {
  log_setup "Setting up Fly.io deployment..."

  if [[ -f "$SCRIPT_DIR/setup-fly-deployment.sh" ]]; then
    if $DRY_RUN; then
      echo "  Would run: $SCRIPT_DIR/setup-fly-deployment.sh"
    else
      "$SCRIPT_DIR/setup-fly-deployment.sh"
    fi
    log_pass "Fly.io configured"
  else
    # Basic Fly setup
    if command -v fly &>/dev/null; then
      run_step "Checking Fly auth" "fly auth whoami"
      log_pass "Fly.io ready"
    else
      log_warn "Fly CLI not installed"
    fi
  fi
}

setup_hooks() {
  log_setup "Setting up git hooks..."

  if [[ -f "$SCRIPT_DIR/enforce.sh" ]]; then
    if $DRY_RUN; then
      echo "  Would run: $SCRIPT_DIR/enforce.sh install all"
    else
      "$SCRIPT_DIR/enforce.sh" install all
    fi
  elif [[ -f "$SCRIPT_DIR/setup-hooks.sh" ]]; then
    if $DRY_RUN; then
      echo "  Would run: $SCRIPT_DIR/setup-hooks.sh"
    else
      "$SCRIPT_DIR/setup-hooks.sh"
    fi
  else
    log_warn "No hook setup script found"
  fi

  log_pass "Git hooks configured"
}

setup_quality() {
  log_setup "Setting up quality gates..."

  if [[ -f "$SCRIPT_DIR/setup-quality-gates.sh" ]]; then
    if $DRY_RUN; then
      echo "  Would run: $SCRIPT_DIR/setup-quality-gates.sh"
    else
      "$SCRIPT_DIR/setup-quality-gates.sh"
    fi
    log_pass "Quality gates configured"
  else
    # Basic quality setup
    run_step "Checking compilation" "mix compile --warnings-as-errors"
    run_step "Checking Credo" "mix credo --strict || true"
    log_pass "Basic quality checks passed"
  fi
}

setup_osint() {
  log_setup "Setting up OSINT tools..."

  if [[ -f "$SCRIPT_DIR/bootstrap_osint_tools.sh" ]]; then
    if $DRY_RUN; then
      echo "  Would run: $SCRIPT_DIR/bootstrap_osint_tools.sh"
    else
      "$SCRIPT_DIR/bootstrap_osint_tools.sh"
    fi
    log_pass "OSINT tools configured"
  else
    log_warn "bootstrap_osint_tools.sh not found"
  fi
}

# -------------------------------------------------------------------------------
# Command Implementations
# -------------------------------------------------------------------------------

cmd_all() {
  print_header "FULL ENVIRONMENT SETUP"

  local start_time
  start_time=$(date +%s)

  setup_deps
  setup_database
  setup_services
  setup_hooks
  setup_quality
  setup_mcp

  local end_time elapsed
  end_time=$(date +%s)
  elapsed=$((end_time - start_time))

  echo ""
  log_pass "Full setup complete in ${elapsed}s"
  echo ""
  echo -e "  ${BOLD}Next steps:${NC}"
  echo "    1. Start the server: mix phx.server"
  echo "    2. Visit: http://localhost:4000"
  echo ""
}

cmd_dev() {
  print_header "DEVELOPMENT ENVIRONMENT SETUP"

  setup_deps
  setup_database
  setup_hooks

  log_pass "Development environment ready"
  echo ""
  echo -e "  Run: ${CYAN}mix phx.server${NC}"
  echo ""
}

cmd_test() {
  print_header "TEST ENVIRONMENT SETUP"

  run_step "Setting up test database" "MIX_ENV=test mix ecto.create"
  run_step "Running test migrations" "MIX_ENV=test mix ecto.migrate"

  log_pass "Test environment ready"
  echo ""
  echo -e "  Run: ${CYAN}mix test${NC}"
  echo ""
}

cmd_services() {
  print_header "STARTING SERVICES"
  setup_services
}

cmd_start() {
  cmd_services
}

cmd_stop() {
  print_header "STOPPING SERVICES"

  if command -v docker-compose &>/dev/null && [[ -f "docker-compose.yml" ]]; then
    run_step "Stopping Docker services" "docker-compose down"
  else
    log_warn "No service stop mechanism found"
  fi
}

cmd_restart() {
  cmd_stop
  cmd_start
}

cmd_status() {
  print_header "SERVICE STATUS"

  echo -e "  ${BOLD}Colima (Docker backend):${NC}"
  if command -v colima &>/dev/null; then
    colima status 2>&1 | sed 's/^/    /' || true
  else
    echo "    colima not installed (brew install colima)"
  fi

  echo ""
  echo -e "  ${BOLD}Docker Services:${NC}"
  if command -v docker &>/dev/null; then
    docker ps --format "table {{.Names}}\t{{.Status}}\t{{.Ports}}" 2>/dev/null || echo "    No Docker services"
  else
    echo "    Docker not installed"
  fi

  echo ""
  echo -e "  ${BOLD}Phoenix Server:${NC}"
  if pgrep -f "beam.*phx" &>/dev/null; then
    echo -e "    ${GREEN}Running${NC}"
  else
    echo -e "    ${YELLOW}Not running${NC}"
  fi

  echo ""
  echo -e "  ${BOLD}Database:${NC}"
  if pg_isready &>/dev/null; then
    echo -e "    ${GREEN}PostgreSQL ready${NC}"
  else
    echo -e "    ${YELLOW}PostgreSQL not available${NC}"
  fi

  echo ""
}

cmd_deps() {
  print_header "INSTALLING DEPENDENCIES"
  SKIP_DEPS=false
  setup_deps
}

cmd_mcp() {
  print_header "MCP SERVER SETUP"
  setup_mcp
}

cmd_fly() {
  print_header "FLY.IO DEPLOYMENT SETUP"
  setup_fly
}

cmd_hooks() {
  print_header "GIT HOOKS SETUP"
  setup_hooks
}

cmd_quality() {
  print_header "QUALITY GATES SETUP"
  setup_quality
}

cmd_osint() {
  print_header "OSINT TOOLS SETUP"
  setup_osint
}

cmd_db() {
  print_header "DATABASE SETUP"
  setup_database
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
    --force) FORCE=true; shift ;;
    --skip-deps) SKIP_DEPS=true; shift ;;
    --skip-services) SKIP_SERVICES=true; shift ;;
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
    dev|development) cmd_dev ;;
    test) cmd_test ;;
    services|svc) cmd_services ;;
    start) cmd_start ;;
    stop) cmd_stop ;;
    restart) cmd_restart ;;
    status|st) cmd_status ;;
    deps|dependencies) cmd_deps ;;
    mcp) cmd_mcp ;;
    fly) cmd_fly ;;
    hooks) cmd_hooks ;;
    quality|q) cmd_quality ;;
    osint) cmd_osint ;;
    db|database) cmd_db ;;
    help|-h|--help) show_help ;;
    *)
      echo "Unknown command: $CMD" >&2
      echo "Use --help for usage"
      exit 1
      ;;
  esac
}

main
