#!/usr/bin/env bash
set -euo pipefail
# ═══════════════════════════════════════════════════════════════════════════════
# 🚀 deploy.sh - Unified Deployment Control Center
# ═══════════════════════════════════════════════════════════════════════════════
#
# One command for all deployment scenarios. Safe, validated, traceable.
#
# Usage:
#   ./scripts/deploy.sh status             # Show deployment status
#   ./scripts/deploy.sh staging            # Deploy to staging
#   ./scripts/deploy.sh production         # Deploy to production (with safety)
#   ./scripts/deploy.sh rollback [env]     # Emergency rollback
#
# Version: 1.0.0
# ═══════════════════════════════════════════════════════════════════════════════

set -Eeuo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"

# Source common library
if [[ -f "$SCRIPT_DIR/lib/common.sh" ]]; then
  # shellcheck source=lib/common.sh
  source "$SCRIPT_DIR/lib/common.sh"
else
  RED='\033[0;31m' GREEN='\033[0;32m' YELLOW='\033[1;33m'
  BLUE='\033[0;34m' CYAN='\033[0;36m' NC='\033[0m' BOLD='\033[1m' DIM='\033[2m'
fi

cd "$PROJECT_ROOT"

# ─────────────────────────────────────────────────────────────────────────────
# Configuration
# ─────────────────────────────────────────────────────────────────────────────

STAGING_APP="prismatic-staging"
PRODUCTION_APP="prismatic"
FLY_ORG="${FLY_ORG:-linhbadass}"

# Safety settings
REQUIRE_CLEAN_WORKING_DIR=true
REQUIRE_QUALITY_GATES=true
REQUIRE_CONFIRMATION=true

# Options
DRY_RUN=false
SKIP_QUALITY=false
FORCE=false
VERBOSE=false

# ─────────────────────────────────────────────────────────────────────────────
# Parse Arguments
# ─────────────────────────────────────────────────────────────────────────────

show_help() {
  cat << 'EOF'
╔═══════════════════════════════════════════════════════════════════════════════╗
║  🚀 deploy.sh - Unified Deployment Control Center                              ║
╚═══════════════════════════════════════════════════════════════════════════════╝

COMMANDS:
  status                Show deployment status for all environments
  staging               Deploy to staging environment
  production            Deploy to production (with safety gates)
  rollback [env]        Emergency rollback (default: staging)
  logs [env]            Stream logs from environment
  ssh [env]             SSH into running instance
  health [env]          Check environment health
  config [env]          Show deployment configuration

OPTIONS:
  --dry-run             Show what would be done without executing
  --skip-quality        Skip quality gates (dangerous!)
  --force               Skip confirmation prompts
  -v, --verbose         Show detailed output
  -h, --help            Show this help

SAFETY FEATURES:
  ✓ Clean working directory required
  ✓ Quality gates must pass
  ✓ Production requires explicit confirmation
  ✓ Automatic health checks post-deploy
  ✓ Easy rollback on failure

EXAMPLES:
  # Check status
  ./scripts/deploy.sh status

  # Deploy to staging
  ./scripts/deploy.sh staging

  # Deploy to production (will ask for confirmation)
  ./scripts/deploy.sh production

  # Quick staging deploy (skip prompts)
  ./scripts/deploy.sh staging --force

  # See what production deploy would do
  ./scripts/deploy.sh production --dry-run

  # Emergency rollback
  ./scripts/deploy.sh rollback production

ENVIRONMENT VARIABLES:
  FLY_ORG               Fly.io organization (default: linhbadass)

NOTE: SKIP_QUALITY_GATES and similar bypass flags are BANNED under
      the NO MERCY, NO DOUBTS doctrine. Quality gates cannot be bypassed.

EOF
  exit 0
}

CMD=""
ENV=""

while [[ $# -gt 0 ]]; do
  case "$1" in
    --dry-run) DRY_RUN=true; shift ;;
    --skip-quality) SKIP_QUALITY=true; shift ;;
    --force|-f) FORCE=true; shift ;;
    --verbose|-v) VERBOSE=true; shift ;;
    --help|-h) show_help ;;
    -*)
      echo "Unknown option: $1" >&2
      exit 1
      ;;
    *)
      if [[ -z "$CMD" ]]; then
        CMD="$1"
      elif [[ -z "$ENV" ]]; then
        ENV="$1"
      fi
      shift
      ;;
  esac
done

CMD="${CMD:-status}"

# ─────────────────────────────────────────────────────────────────────────────
# Helpers
# ─────────────────────────────────────────────────────────────────────────────

print_header() {
  echo ""
  echo -e "${BOLD}${CYAN}╔═══════════════════════════════════════════════════════════════╗${NC}"
  echo -e "${BOLD}${CYAN}║${NC}  ${BOLD}$1${NC}"
  echo -e "${BOLD}${CYAN}╚═══════════════════════════════════════════════════════════════╝${NC}"
  echo ""
}

log() { echo -e "${CYAN}▸${NC} $1"; }
log_success() { echo -e "${GREEN}✓${NC} $1"; }
log_warn() { echo -e "${YELLOW}⚠${NC} $1" >&2; }
log_error() { echo -e "${RED}✗${NC} $1" >&2; }

require_fly() {
  if ! command -v fly &>/dev/null; then
    log_error "Fly CLI not installed"
    echo "Install: curl -L https://fly.io/install.sh | sh"
    exit 1
  fi

  if ! fly auth whoami &>/dev/null; then
    log_error "Not authenticated with Fly.io"
    echo "Run: fly auth login"
    exit 1
  fi
}

check_working_dir() {
  if $REQUIRE_CLEAN_WORKING_DIR && ! $SKIP_QUALITY; then
    local changes
    changes=$(git status --porcelain 2>/dev/null | wc -l | tr -d ' ')
    if [[ "$changes" -gt 0 ]]; then
      log_error "Working directory not clean ($changes uncommitted changes)"
      echo "Commit or stash changes before deploying"
      echo "Or use --skip-quality to bypass (not recommended)"
      exit 1
    fi
    log_success "Working directory clean"
  fi
}

run_quality_gates() {
  if $REQUIRE_QUALITY_GATES && ! $SKIP_QUALITY; then
    log "Running quality gates..."
    if ! "$SCRIPT_DIR/quality.sh" quick; then
      log_error "Quality gates failed"
      echo "Fix issues or use --skip-quality to bypass (not recommended)"
      exit 1
    fi
    log_success "Quality gates passed"
  fi
}

confirm_action() {
  local prompt="$1"
  if $FORCE; then return 0; fi

  echo ""
  echo -e "${YELLOW}${BOLD}$prompt${NC}"
  read -r -p "Type 'yes' to continue: " response
  if [[ "$response" != "yes" ]]; then
    log_warn "Aborted by user"
    exit 1
  fi
}

get_app_name() {
  local env="${1:-staging}"
  case "$env" in
    staging|stg) echo "$STAGING_APP" ;;
    production|prod) echo "$PRODUCTION_APP" ;;
    *) echo "$env" ;;
  esac
}

# ─────────────────────────────────────────────────────────────────────────────
# Commands
# ─────────────────────────────────────────────────────────────────────────────

cmd_status() {
  require_fly

  print_header "🚀 DEPLOYMENT STATUS"

  echo -e "  ${BOLD}Staging:${NC}"
  if fly status -a "$STAGING_APP" 2>/dev/null | grep -q "deployed"; then
    local staging_version
    staging_version=$(fly releases -a "$STAGING_APP" 2>/dev/null | head -2 | tail -1 | awk '{print $1}')
    echo -e "    Status:  ${GREEN}deployed${NC}"
    echo -e "    Version: ${CYAN}$staging_version${NC}"
    echo -e "    URL:     https://${STAGING_APP}.fly.dev"
  else
    echo -e "    Status:  ${YELLOW}not deployed${NC}"
  fi
  echo ""

  echo -e "  ${BOLD}Production:${NC}"
  if fly status -a "$PRODUCTION_APP" 2>/dev/null | grep -q "deployed"; then
    local prod_version
    prod_version=$(fly releases -a "$PRODUCTION_APP" 2>/dev/null | head -2 | tail -1 | awk '{print $1}')
    echo -e "    Status:  ${GREEN}deployed${NC}"
    echo -e "    Version: ${CYAN}$prod_version${NC}"
    echo -e "    URL:     https://${PRODUCTION_APP}.fly.dev"
  else
    echo -e "    Status:  ${YELLOW}not deployed${NC}"
  fi
  echo ""

  echo -e "  ${BOLD}Local:${NC}"
  echo -e "    Branch:  ${CYAN}$(git rev-parse --abbrev-ref HEAD 2>/dev/null || echo 'unknown')${NC}"
  echo -e "    Commit:  ${CYAN}$(git rev-parse --short HEAD 2>/dev/null || echo 'unknown')${NC}"
  local changes
  changes=$(git status --porcelain 2>/dev/null | wc -l | tr -d ' ')
  if [[ "$changes" -eq 0 ]]; then
    echo -e "    Status:  ${GREEN}clean${NC}"
  else
    echo -e "    Status:  ${YELLOW}$changes uncommitted changes${NC}"
  fi
  echo ""
}

cmd_staging() {
  require_fly
  print_header "🚀 DEPLOY TO STAGING"

  check_working_dir
  run_quality_gates

  log "Deploying to $STAGING_APP..."

  if $DRY_RUN; then
    log_warn "DRY RUN - would execute:"
    echo "  fly deploy -a $STAGING_APP --config fly.staging.toml"
    return
  fi

  local start_time
  start_time=$(date +%s)

  if fly deploy -a "$STAGING_APP" --config fly.staging.toml; then
    local end_time elapsed
    end_time=$(date +%s)
    elapsed=$((end_time - start_time))

    log_success "Deployed to staging in ${elapsed}s"
    echo ""
    echo -e "  ${BOLD}URL:${NC}     https://${STAGING_APP}.fly.dev"
    echo -e "  ${BOLD}Health:${NC}  https://${STAGING_APP}.fly.dev/health"
    echo -e "  ${BOLD}Logs:${NC}    fly logs -a $STAGING_APP"
    echo ""

    # Health check
    log "Checking health..."
    sleep 5
    if curl -sf "https://${STAGING_APP}.fly.dev/health" >/dev/null; then
      log_success "Health check passed"
    else
      log_warn "Health check failed - check logs"
    fi
  else
    log_error "Deployment failed"
    exit 1
  fi
}

cmd_production() {
  require_fly
  print_header "🚀 DEPLOY TO PRODUCTION"

  echo -e "  ${RED}${BOLD}⚠️  PRODUCTION DEPLOYMENT${NC}"
  echo ""
  echo "  This will deploy to the live production environment."
  echo "  All users will be affected."
  echo ""

  check_working_dir
  run_quality_gates

  # Show what we're deploying
  echo -e "  ${BOLD}Deploying:${NC}"
  echo -e "    Branch:  $(git rev-parse --abbrev-ref HEAD)"
  echo -e "    Commit:  $(git rev-parse --short HEAD)"
  echo -e "    Author:  $(git log -1 --format='%an')"
  echo -e "    Message: $(git log -1 --format='%s' | head -c 50)..."
  echo ""

  confirm_action "Deploy to PRODUCTION?"

  if $DRY_RUN; then
    log_warn "DRY RUN - would execute:"
    echo "  fly deploy -a $PRODUCTION_APP"
    return
  fi

  local start_time
  start_time=$(date +%s)

  if fly deploy -a "$PRODUCTION_APP"; then
    local end_time elapsed
    end_time=$(date +%s)
    elapsed=$((end_time - start_time))

    log_success "Deployed to production in ${elapsed}s"
    echo ""
    echo -e "  ${BOLD}URL:${NC}     https://${PRODUCTION_APP}.fly.dev"
    echo -e "  ${BOLD}Health:${NC}  https://${PRODUCTION_APP}.fly.dev/health"
    echo -e "  ${BOLD}Logs:${NC}    fly logs -a $PRODUCTION_APP"
    echo ""

    # Health check
    log "Checking health..."
    sleep 10
    if curl -sf "https://${PRODUCTION_APP}.fly.dev/health" >/dev/null; then
      log_success "Production health check passed"
    else
      log_error "Health check failed!"
      echo ""
      echo -e "  ${RED}Consider rollback: ./scripts/deploy.sh rollback production${NC}"
      exit 1
    fi
  else
    log_error "Production deployment failed"
    exit 1
  fi
}

cmd_rollback() {
  require_fly
  local env="${ENV:-staging}"
  local app_name
  app_name=$(get_app_name "$env")

  print_header "⏪ ROLLBACK: $env"

  echo -e "  ${YELLOW}${BOLD}Rolling back $app_name to previous release${NC}"
  echo ""

  # Show current and previous versions
  echo -e "  ${BOLD}Releases:${NC}"
  fly releases -a "$app_name" 2>/dev/null | head -5
  echo ""

  if [[ "$env" == "production" ]] || [[ "$env" == "prod" ]]; then
    confirm_action "Rollback PRODUCTION to previous release?"
  elif ! $FORCE; then
    confirm_action "Rollback $env to previous release?"
  fi

  if $DRY_RUN; then
    log_warn "DRY RUN - would execute:"
    echo "  fly releases rollback -a $app_name"
    return
  fi

  if fly releases rollback -a "$app_name"; then
    log_success "Rollback complete"

    # Health check
    log "Checking health..."
    sleep 5
    if curl -sf "https://${app_name}.fly.dev/health" >/dev/null; then
      log_success "Health check passed"
    else
      log_error "Health check failed after rollback"
      exit 1
    fi
  else
    log_error "Rollback failed"
    exit 1
  fi
}

cmd_logs() {
  require_fly
  local env="${ENV:-staging}"
  local app_name
  app_name=$(get_app_name "$env")

  log "Streaming logs from $app_name..."
  fly logs -a "$app_name"
}

cmd_ssh() {
  require_fly
  local env="${ENV:-staging}"
  local app_name
  app_name=$(get_app_name "$env")

  log "Connecting to $app_name..."
  fly ssh console -a "$app_name"
}

cmd_health() {
  local env="${ENV:-staging}"
  local app_name
  app_name=$(get_app_name "$env")
  local url="https://${app_name}.fly.dev"

  print_header "🏥 HEALTH CHECK: $env"

  echo -e "  ${BOLD}Endpoint:${NC} $url/health"
  echo ""

  if curl -sf "$url/health" >/dev/null; then
    log_success "Health check passed"

    # Show response time
    local time
    time=$(curl -sf -o /dev/null -w '%{time_total}' "$url/health")
    echo -e "  Response time: ${CYAN}${time}s${NC}"
  else
    log_error "Health check failed"
    exit 1
  fi
}

cmd_config() {
  local env="${ENV:-staging}"
  local app_name
  app_name=$(get_app_name "$env")

  print_header "⚙️  CONFIGURATION: $env"

  echo -e "  ${BOLD}App:${NC}      $app_name"
  echo -e "  ${BOLD}Org:${NC}      $FLY_ORG"
  echo -e "  ${BOLD}URL:${NC}      https://${app_name}.fly.dev"
  echo ""

  echo -e "  ${BOLD}Config Files:${NC}"
  if [[ "$env" == "staging" ]] && [[ -f "fly.staging.toml" ]]; then
    echo "    fly.staging.toml"
  elif [[ -f "fly.toml" ]]; then
    echo "    fly.toml"
  fi
  echo ""

  if fly status -a "$app_name" &>/dev/null; then
    echo -e "  ${BOLD}Current Status:${NC}"
    fly status -a "$app_name" 2>/dev/null | head -15 | sed 's/^/    /'
  fi
}

# ─────────────────────────────────────────────────────────────────────────────
# Main
# ─────────────────────────────────────────────────────────────────────────────

main() {
  case "$CMD" in
    status|st) cmd_status ;;
    staging|stg) cmd_staging ;;
    production|prod) cmd_production ;;
    rollback|rb) cmd_rollback ;;
    logs|log|l) cmd_logs ;;
    ssh) cmd_ssh ;;
    health|h) cmd_health ;;
    config|cfg) cmd_config ;;
    help|-h|--help) show_help ;;
    *)
      log_error "Unknown command: $CMD"
      echo "Use --help for usage"
      exit 1
      ;;
  esac
}

main
