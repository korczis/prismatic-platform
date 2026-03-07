#!/usr/bin/env bash
set -euo pipefail
# ===============================================================================
# enforce.sh - Unified Enforcement Control Center
# ===============================================================================
#
# Central orchestrator for all enforcement, hooks, and policy operations.
# Part of the Scripts Mycelial Network - ENFORCEMENT CLUSTER.
#
# Usage:
#   ./scripts/enforce.sh                    # Show help
#   ./scripts/enforce.sh install            # Install all enforcement hooks
#   ./scripts/enforce.sh pre-commit         # Run pre-commit checks
#   ./scripts/enforce.sh propagate          # Propagate enforcement patterns
#   ./scripts/enforce.sh status             # Show enforcement status
#   ./scripts/enforce.sh verify             # Verify enforcement is active
#
# Version: 1.0.0
# Mycelial Cluster: ENFORCEMENT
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
  ENFORCE.SH - Unified Enforcement Control Center
================================================================================

MYCELIAL CLUSTER: ENFORCEMENT
PATTERN: orchestrator-dispatch
DOCTRINE: NO MERCY, NO DOUBTS

COMMANDS:
  install [type]        Install enforcement hooks
                        Types: all, pre-commit, archer, coverage, no-mercy, ultimate
  uninstall             Remove enforcement hooks (DANGEROUS)
  pre-commit            Run pre-commit enforcement manually
  propagate [pattern]   Propagate enforcement patterns
                        Patterns: all, nmnd, nabla, error-handling
  status                Show current enforcement status
  verify                Verify enforcement is properly installed
  audit                 Run enforcement audit

HOOK TYPES:
  pre-commit            Standard pre-commit hook
  archer                Archer Supreme enforcement
  coverage              Coverage enforcement
  no-mercy              No Mercy mode enforcement
  ultimate              Ultimate enforcement (all combined)

OPTIONS:
  --force               Force operation without confirmation
  -v, --verbose         Show detailed output
  -q, --quiet           Show only errors
  --dry-run             Show what would be done
  -h, --help            Show this help

MEMBER SCRIPTS:
  Pre-Commit Hooks:
    pre-commit-orchestrator.sh        Main pre-commit orchestrator
    pre-commit-no-mercy.sh            No mercy enforcement
    pre-commit-qdp.sh                 QDP enforcement
    pre-commit-supreme-v2.sh          Supreme enforcement
    pre_commit_quality_gates.sh       Quality gates

  Hook Installers:
    install-archer-supreme-hooks.sh   Archer hooks
    install-coverage-hooks.sh         Coverage hooks
    install-no-mercy-hooks.sh         No mercy hooks
    install-ultimate-enforcement-hooks.sh  Ultimate hooks
    install-git-hooks.sh              Generic git hooks

  Setup Scripts:
    setup-absolute-enforcement-v7.sh  Enforcement v7
    setup-quality-enforcement.sh      Quality enforcement
    setup-qdp-enforcement.sh          QDP enforcement
    setup-credo-enforcement.sh        Credo enforcement
    setup-gitlab-enforcement.sh       GitLab enforcement
    setup-hardwired-gating.sh         Hardwired gating
    setup-core-lock-enforcement.sh    Core lock

  Propagators:
    error-handling-propagator.sh      Error handling patterns
    propagate-nmnd-enforcement.sh     NM/ND enforcement
    propagate-nabla-integration.sh    Nabla integration
    mycelial-propagation-engine.sh    Mycelial patterns

EXAMPLES:
  # Install all enforcement
  ./scripts/enforce.sh install all

  # Install just pre-commit hooks
  ./scripts/enforce.sh install pre-commit

  # Check enforcement status
  ./scripts/enforce.sh status

  # Verify hooks are working
  ./scripts/enforce.sh verify

  # Propagate NM/ND enforcement
  ./scripts/enforce.sh propagate nmnd

EXIT CODES:
  0  Operation successful
  1  Operation failed

NO MERCY / NO DOUBTS:
  This cluster enforces the NO MERCY, NO DOUBTS doctrine.
  - All bypass flags are BANNED
  - All commits MUST pass quality gates
  - No exceptions, no excuses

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

log_enforce() {
  $QUIET && return
  echo -e "${CYAN}[ENFORCE]${NC} $1"
}

log_pass() {
  echo -e "${GREEN}[PASS]${NC} $1"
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

# -------------------------------------------------------------------------------
# Installation Functions
# -------------------------------------------------------------------------------

install_precommit() {
  log_enforce "Installing pre-commit hook..."

  local hook_dir="$PROJECT_ROOT/.git/hooks"
  local hook_file="$hook_dir/pre-commit"

  if $DRY_RUN; then
    echo "Would create: $hook_file"
    return 0
  fi

  mkdir -p "$hook_dir"

  cat > "$hook_file" << 'HOOK'
#!/usr/bin/env bash
# Pre-commit hook - Unified Enforcement
# Generated by enforce.sh
# DOCTRINE: NO MERCY, NO DOUBTS

set -Eeuo pipefail

SCRIPT_DIR="$(cd "$(dirname "$0")/../.." && pwd)/scripts"

# Run the unified quality control
if [[ -f "$SCRIPT_DIR/quality.sh" ]]; then
  exec "$SCRIPT_DIR/quality.sh" pre-commit
elif [[ -f "$SCRIPT_DIR/pre-commit-orchestrator.sh" ]]; then
  exec "$SCRIPT_DIR/pre-commit-orchestrator.sh"
else
  echo "ERROR: No pre-commit script found"
  exit 1
fi
HOOK

  chmod +x "$hook_file"
  log_pass "Pre-commit hook installed"
}

install_archer() {
  log_enforce "Installing Archer Supreme hooks..."

  if [[ -f "$SCRIPT_DIR/install-archer-supreme-hooks.sh" ]]; then
    if $DRY_RUN; then
      echo "Would run: $SCRIPT_DIR/install-archer-supreme-hooks.sh"
    else
      "$SCRIPT_DIR/install-archer-supreme-hooks.sh"
    fi
  else
    log_warn "install-archer-supreme-hooks.sh not found, installing basic hook"
    install_precommit
  fi
}

install_coverage() {
  log_enforce "Installing coverage hooks..."

  if [[ -f "$SCRIPT_DIR/install-coverage-hooks.sh" ]]; then
    if $DRY_RUN; then
      echo "Would run: $SCRIPT_DIR/install-coverage-hooks.sh"
    else
      "$SCRIPT_DIR/install-coverage-hooks.sh"
    fi
  else
    log_warn "install-coverage-hooks.sh not found"
  fi
}

install_nomercy() {
  log_enforce "Installing No Mercy hooks..."

  if [[ -f "$SCRIPT_DIR/install-no-mercy-hooks.sh" ]]; then
    if $DRY_RUN; then
      echo "Would run: $SCRIPT_DIR/install-no-mercy-hooks.sh"
    else
      "$SCRIPT_DIR/install-no-mercy-hooks.sh"
    fi
  else
    log_warn "install-no-mercy-hooks.sh not found, installing basic hook"
    install_precommit
  fi
}

install_ultimate() {
  log_enforce "Installing Ultimate enforcement hooks..."

  if [[ -f "$SCRIPT_DIR/install-ultimate-enforcement-hooks.sh" ]]; then
    if $DRY_RUN; then
      echo "Would run: $SCRIPT_DIR/install-ultimate-enforcement-hooks.sh"
    else
      "$SCRIPT_DIR/install-ultimate-enforcement-hooks.sh"
    fi
  else
    log_warn "install-ultimate-enforcement-hooks.sh not found, installing all available"
    install_precommit
    install_archer
    install_coverage
  fi
}

install_all() {
  print_header "INSTALLING ALL ENFORCEMENT HOOKS"
  install_precommit
  install_archer
  install_coverage

  # Additional setup
  if [[ -f "$SCRIPT_DIR/setup-quality-enforcement.sh" ]]; then
    log_enforce "Running quality enforcement setup..."
    if ! $DRY_RUN; then
      "$SCRIPT_DIR/setup-quality-enforcement.sh" 2>/dev/null || true
    fi
  fi

  log_pass "All enforcement installed"
}

# -------------------------------------------------------------------------------
# Propagation Functions
# -------------------------------------------------------------------------------

propagate_nmnd() {
  log_enforce "Propagating NO MERCY / NO DOUBTS enforcement..."

  if [[ -f "$SCRIPT_DIR/propagate-nmnd-enforcement.sh" ]]; then
    if $DRY_RUN; then
      echo "Would run: $SCRIPT_DIR/propagate-nmnd-enforcement.sh"
    else
      "$SCRIPT_DIR/propagate-nmnd-enforcement.sh"
    fi
  else
    log_warn "propagate-nmnd-enforcement.sh not found"
  fi
}

propagate_nabla() {
  log_enforce "Propagating Nabla integration..."

  if [[ -f "$SCRIPT_DIR/propagate-nabla-integration.sh" ]]; then
    if $DRY_RUN; then
      echo "Would run: $SCRIPT_DIR/propagate-nabla-integration.sh"
    else
      "$SCRIPT_DIR/propagate-nabla-integration.sh"
    fi
  else
    log_warn "propagate-nabla-integration.sh not found"
  fi
}

propagate_error_handling() {
  log_enforce "Propagating error handling patterns..."

  if [[ -f "$SCRIPT_DIR/error-handling-propagator.sh" ]]; then
    if $DRY_RUN; then
      echo "Would run: $SCRIPT_DIR/error-handling-propagator.sh"
    else
      "$SCRIPT_DIR/error-handling-propagator.sh"
    fi
  else
    log_warn "error-handling-propagator.sh not found"
  fi
}

propagate_all() {
  print_header "PROPAGATING ALL ENFORCEMENT PATTERNS"
  propagate_nmnd
  propagate_nabla
  propagate_error_handling
  log_pass "All patterns propagated"
}

# -------------------------------------------------------------------------------
# Status and Verification
# -------------------------------------------------------------------------------

cmd_status() {
  print_header "ENFORCEMENT STATUS"

  # Check git hooks
  echo -e "  ${BOLD}Git Hooks:${NC}"
  local hook_dir="$PROJECT_ROOT/.git/hooks"

  if [[ -f "$hook_dir/pre-commit" ]] && [[ -x "$hook_dir/pre-commit" ]]; then
    echo -e "    ${GREEN}+${NC} pre-commit: installed"
  else
    echo -e "    ${RED}x${NC} pre-commit: not installed"
  fi

  if [[ -f "$hook_dir/commit-msg" ]] && [[ -x "$hook_dir/commit-msg" ]]; then
    echo -e "    ${GREEN}+${NC} commit-msg: installed"
  else
    echo -e "    ${YELLOW}-${NC} commit-msg: not installed"
  fi

  if [[ -f "$hook_dir/pre-push" ]] && [[ -x "$hook_dir/pre-push" ]]; then
    echo -e "    ${GREEN}+${NC} pre-push: installed"
  else
    echo -e "    ${YELLOW}-${NC} pre-push: not installed"
  fi

  # Check enforcement scripts
  echo ""
  echo -e "  ${BOLD}Enforcement Scripts:${NC}"

  local scripts=(
    "quality.sh"
    "pre-commit-orchestrator.sh"
    "install-archer-supreme-hooks.sh"
    "install-no-mercy-hooks.sh"
    "propagate-nmnd-enforcement.sh"
  )

  for script in "${scripts[@]}"; do
    if [[ -f "$SCRIPT_DIR/$script" ]]; then
      echo -e "    ${GREEN}+${NC} $script"
    else
      echo -e "    ${RED}x${NC} $script (missing)"
    fi
  done

  # Check shared libraries
  echo ""
  echo -e "  ${BOLD}Shared Libraries:${NC}"

  if [[ -f "$SCRIPT_DIR/lib/common.sh" ]]; then
    local loc
    loc=$(wc -l < "$SCRIPT_DIR/lib/common.sh" | tr -d ' ')
    echo -e "    ${GREEN}+${NC} lib/common.sh ($loc LOC)"
  else
    echo -e "    ${RED}x${NC} lib/common.sh (missing)"
  fi

  if [[ -f "$SCRIPT_DIR/lib/steroid.sh" ]]; then
    local loc
    loc=$(wc -l < "$SCRIPT_DIR/lib/steroid.sh" | tr -d ' ')
    echo -e "    ${GREEN}+${NC} lib/steroid.sh ($loc LOC)"
  else
    echo -e "    ${YELLOW}-${NC} lib/steroid.sh (optional)"
  fi

  echo ""
}

cmd_verify() {
  print_header "ENFORCEMENT VERIFICATION"

  local failed=0

  # Test pre-commit hook
  echo -e "  ${BOLD}Testing pre-commit hook:${NC}"
  local hook_file="$PROJECT_ROOT/.git/hooks/pre-commit"

  if [[ -f "$hook_file" ]] && [[ -x "$hook_file" ]]; then
    echo -e "    ${GREEN}+${NC} Hook exists and is executable"

    # Check if it sources our scripts
    if grep -q "quality.sh\|pre-commit" "$hook_file" 2>/dev/null; then
      echo -e "    ${GREEN}+${NC} Hook references enforcement scripts"
    else
      echo -e "    ${YELLOW}!${NC} Hook may not use our enforcement"
    fi
  else
    echo -e "    ${RED}x${NC} Pre-commit hook not installed"
    ((failed++))
  fi

  # Test quality script
  echo ""
  echo -e "  ${BOLD}Testing quality.sh:${NC}"
  if [[ -f "$SCRIPT_DIR/quality.sh" ]]; then
    if "$SCRIPT_DIR/quality.sh" --help &>/dev/null; then
      echo -e "    ${GREEN}+${NC} quality.sh is functional"
    else
      echo -e "    ${RED}x${NC} quality.sh has errors"
      ((failed++))
    fi
  else
    echo -e "    ${RED}x${NC} quality.sh not found"
    ((failed++))
  fi

  # Summary
  echo ""
  if [[ $failed -eq 0 ]]; then
    log_pass "Enforcement verification passed"
  else
    log_fail "Enforcement verification failed ($failed issues)"
    return 1
  fi
}

cmd_precommit() {
  print_header "RUNNING PRE-COMMIT ENFORCEMENT"

  if [[ -f "$SCRIPT_DIR/quality.sh" ]]; then
    "$SCRIPT_DIR/quality.sh" pre-commit
  elif [[ -f "$SCRIPT_DIR/pre-commit-orchestrator.sh" ]]; then
    "$SCRIPT_DIR/pre-commit-orchestrator.sh"
  else
    log_fail "No pre-commit script found"
    return 1
  fi
}

cmd_audit() {
  print_header "ENFORCEMENT AUDIT"

  echo -e "  ${BOLD}Script Compliance Check:${NC}"
  echo ""

  local total=0
  local compliant=0

  # Check all .sh files for error handling
  while IFS= read -r script; do
    ((total++))
    local name
    name=$(basename "$script")

    if grep -q "set -[eEuo]*pipefail\|set -e" "$script" 2>/dev/null; then
      ((compliant++))
      $VERBOSE && echo -e "    ${GREEN}+${NC} $name (error handling)"
    else
      echo -e "    ${RED}x${NC} $name (missing error handling)"
    fi
  done < <(find "$SCRIPT_DIR" -maxdepth 1 -name "*.sh" -type f 2>/dev/null)

  echo ""
  echo -e "  ${BOLD}Compliance:${NC} $compliant/$total scripts ($(( compliant * 100 / total ))%)"
  echo ""
}

# -------------------------------------------------------------------------------
# Uninstall (DANGEROUS)
# -------------------------------------------------------------------------------

cmd_uninstall() {
  if ! $FORCE; then
    echo -e "${RED}${BOLD}WARNING: This will remove enforcement hooks!${NC}"
    echo "This action weakens code quality protection."
    echo ""
    read -r -p "Type 'DISABLE ENFORCEMENT' to continue: " response
    if [[ "$response" != "DISABLE ENFORCEMENT" ]]; then
      log_warn "Aborted"
      return 1
    fi
  fi

  print_header "REMOVING ENFORCEMENT HOOKS"

  local hook_dir="$PROJECT_ROOT/.git/hooks"

  for hook in pre-commit commit-msg pre-push; do
    if [[ -f "$hook_dir/$hook" ]]; then
      if $DRY_RUN; then
        echo "Would remove: $hook_dir/$hook"
      else
        rm -f "$hook_dir/$hook"
        log_warn "Removed: $hook"
      fi
    fi
  done

  log_warn "Enforcement hooks removed"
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
    install|i)
      local type="${ARGS[0]:-all}"
      case "$type" in
        all) install_all ;;
        pre-commit|precommit) install_precommit ;;
        archer) install_archer ;;
        coverage) install_coverage ;;
        no-mercy|nomercy) install_nomercy ;;
        ultimate) install_ultimate ;;
        *) echo "Unknown type: $type"; exit 1 ;;
      esac
      ;;
    uninstall|remove)
      cmd_uninstall
      ;;
    pre-commit|precommit)
      cmd_precommit
      ;;
    propagate|prop)
      local pattern="${ARGS[0]:-all}"
      case "$pattern" in
        all) propagate_all ;;
        nmnd|no-mercy) propagate_nmnd ;;
        nabla) propagate_nabla ;;
        error-handling|errors) propagate_error_handling ;;
        *) echo "Unknown pattern: $pattern"; exit 1 ;;
      esac
      ;;
    status|st)
      cmd_status
      ;;
    verify|check)
      cmd_verify
      ;;
    audit)
      cmd_audit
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
