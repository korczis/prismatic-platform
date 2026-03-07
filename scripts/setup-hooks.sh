#!/bin/bash
set -euo pipefail
# ═══════════════════════════════════════════════════════════════════════════════
# 🔧 setup-hooks.sh - Git Hooks Installation
# ═══════════════════════════════════════════════════════════════════════════════
#
# Install and configure git hooks for the Prismatic platform.
#
# Usage:
#   ./scripts/setup-hooks.sh           # Install all hooks
#   ./scripts/setup-hooks.sh --unify   # Use unified hooks only
#   ./scripts/setup-hooks.sh --remove  # Remove hooks
#   ./scripts/setup-hooks.sh --status  # Show hook status
#
# Version: 1.0.0
# ═══════════════════════════════════════════════════════════════════════════════

set -Eeuo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"
HOOKS_DIR="$PROJECT_ROOT/.git/hooks"
SOURCE_DIR="$PROJECT_ROOT/.githooks"

cd "$PROJECT_ROOT"

# Colors
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
CYAN='\033[0;36m'
NC='\033[0m'
BOLD='\033[1m'
DIM='\033[2m'

# ─────────────────────────────────────────────────────────────────────────────
# Functions
# ─────────────────────────────────────────────────────────────────────────────

print_header() {
  echo ""
  echo -e "${BOLD}${CYAN}╔═══════════════════════════════════════════════════════════════╗${NC}"
  echo -e "${BOLD}${CYAN}║${NC}  ${BOLD}🔧 GIT HOOKS SETUP${NC}                                           ${BOLD}${CYAN}║${NC}"
  echo -e "${BOLD}${CYAN}╚═══════════════════════════════════════════════════════════════╝${NC}"
  echo ""
}

log() { echo -e "${CYAN}▸${NC} $1"; }
log_success() { echo -e "${GREEN}✓${NC} $1"; }
log_warn() { echo -e "${YELLOW}⚠${NC} $1"; }
log_error() { echo -e "${RED}✗${NC} $1"; }

install_hook() {
  local hook_name="$1"
  local source_file="$2"
  local target="$HOOKS_DIR/$hook_name"

  if [[ -f "$SOURCE_DIR/$source_file" ]]; then
    # Backup existing hook if it's not a symlink to our hooks
    if [[ -f "$target" ]] && [[ ! -L "$target" ]]; then
      mv "$target" "$target.backup.$(date +%s)"
      log_warn "Backed up existing $hook_name"
    fi

    # Create symlink
    ln -sf "../../.githooks/$source_file" "$target"
    chmod +x "$SOURCE_DIR/$source_file"
    log_success "Installed $hook_name → $source_file"
  else
    log_error "Source not found: $source_file"
    return 1
  fi
}

show_status() {
  echo -e "  ${BOLD}Hook Status:${NC}"
  echo ""

  for hook in pre-commit pre-push commit-msg post-commit; do
    local target="$HOOKS_DIR/$hook"
    if [[ -L "$target" ]]; then
      local link_target
      link_target=$(readlink "$target")
      echo -e "  ${GREEN}✓${NC} $hook → ${DIM}$link_target${NC}"
    elif [[ -f "$target" ]]; then
      echo -e "  ${YELLOW}◆${NC} $hook ${DIM}(custom file)${NC}"
    else
      echo -e "  ${DIM}○ $hook (not installed)${NC}"
    fi
  done
  echo ""
}

cmd_install() {
  print_header

  log "Installing git hooks..."
  echo ""

  mkdir -p "$HOOKS_DIR"

  # Install hooks
  install_hook "pre-commit" "pre-commit-unified"
  install_hook "pre-push" "pre-push"
  install_hook "commit-msg" "commit-msg"
  install_hook "post-commit" "post-commit"

  echo ""
  log_success "Git hooks installed"
  echo ""

  show_status
}

cmd_unify() {
  print_header

  log "Installing unified hooks only..."
  echo ""

  mkdir -p "$HOOKS_DIR"

  # Only install the unified pre-commit hook
  install_hook "pre-commit" "pre-commit-unified"

  echo ""
  log_success "Unified hooks installed"
  echo ""

  show_status
}

cmd_remove() {
  print_header

  log "Removing git hooks..."
  echo ""

  for hook in pre-commit pre-push commit-msg post-commit; do
    local target="$HOOKS_DIR/$hook"
    if [[ -L "$target" ]]; then
      rm "$target"
      log_success "Removed $hook"
    elif [[ -f "$target" ]]; then
      log_warn "Skipping $hook (not our symlink)"
    fi
  done

  echo ""
  log_success "Git hooks removed"
  echo ""
}

cmd_status() {
  print_header
  show_status
}

cmd_help() {
  cat << 'EOF'
╔═══════════════════════════════════════════════════════════════════════════════╗
║  🔧 setup-hooks.sh - Git Hooks Installation                                   ║
╚═══════════════════════════════════════════════════════════════════════════════╝

USAGE:
  ./scripts/setup-hooks.sh [command]

COMMANDS:
  install     Install all configured git hooks (default)
  unify       Install only the unified pre-commit hook
  remove      Remove all installed hooks
  status      Show current hook status
  help        Show this help

HOOKS INSTALLED:
  pre-commit    Quality checks before commit (format, compile, hygiene, credo)
  pre-push      Validation before push
  commit-msg    Commit message validation
  post-commit   Post-commit notifications

EXAMPLES:
  # Install all hooks
  ./scripts/setup-hooks.sh

  # Check current status
  ./scripts/setup-hooks.sh status

  # Use minimal setup (unified pre-commit only)
  ./scripts/setup-hooks.sh unify

  # Remove all hooks
  ./scripts/setup-hooks.sh remove

SECURITY NOTE:
  SKIP_QUALITY_GATES and all bypass flags are BANNED under the
  NO MERCY, NO DOUBTS doctrine. Quality gates cannot be bypassed.
  Fix quality issues properly before committing.

EOF
  exit 0
}

# ─────────────────────────────────────────────────────────────────────────────
# Main
# ─────────────────────────────────────────────────────────────────────────────

main() {
  local cmd="${1:-install}"

  case "$cmd" in
    install) cmd_install ;;
    unify|--unify) cmd_unify ;;
    remove|--remove) cmd_remove ;;
    status|--status) cmd_status ;;
    help|-h|--help) cmd_help ;;
    *)
      log_error "Unknown command: $cmd"
      echo "Use --help for usage"
      exit 1
      ;;
  esac
}

main "$@"
