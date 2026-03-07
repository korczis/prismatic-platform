#!/usr/bin/env bash
set -euo pipefail
# ═══════════════════════════════════════════════════════════════════════════════
# 📋 scripts.sh - Script Discovery & Management
# ═══════════════════════════════════════════════════════════════════════════════
#
# Find, explore, and run scripts in the Prismatic platform.
# Self-documenting script registry with fuzzy search and categorization.
#
# Usage:
#   ./scripts/scripts.sh                 # List all scripts with categories
#   ./scripts/scripts.sh search <term>   # Fuzzy search scripts
#   ./scripts/scripts.sh run <script>    # Run a script by name
#   ./scripts/scripts.sh info <script>   # Show script documentation
#   ./scripts/scripts.sh stats           # Script statistics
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
  BLUE='\033[0;34m' CYAN='\033[0;36m' MAGENTA='\033[0;35m'
  NC='\033[0m' BOLD='\033[1m' DIM='\033[2m'
fi

cd "$PROJECT_ROOT"

# ─────────────────────────────────────────────────────────────────────────────
# Script Categories
# ─────────────────────────────────────────────────────────────────────────────

declare -A CATEGORIES
CATEGORIES=(
  ["quality"]="Quality & Testing"
  ["deploy"]="Deployment & Release"
  ["dev"]="Development Tools"
  ["ci"]="CI/CD Integration"
  ["git"]="Git Operations"
  ["security"]="Security"
  ["analysis"]="Code Analysis"
  ["setup"]="Setup & Configuration"
  ["utils"]="Utilities"
  ["verify"]="Verification"
  ["archived"]="Archived (Legacy)"
)

# Categorize script by name/path
categorize_script() {
  local script="$1"
  local name
  name=$(basename "$script" .sh)

  case "$script" in
    */archived*|*legacy*) echo "archived" ;;
    */ci/*) echo "ci" ;;
    */deploy/*|*deploy*|*staging*|*production*) echo "deploy" ;;
    */dev/*) echo "dev" ;;
    */security/*|*vault*|*sobelow*) echo "security" ;;
    */verify/*|*verify*|*validate*|*check*) echo "verify" ;;
    */analysis/*|*analyze*|*coverage*) echo "analysis" ;;
    *quality*|*credo*|*hygiene*|*test*) echo "quality" ;;
    *setup*|*install*|*init*) echo "setup" ;;
    *git*) echo "git" ;;
    *) echo "utils" ;;
  esac
}

# Get script description from header
get_script_description() {
  local script="$1"
  # Try to get description from first comment after shebang
  local desc
  desc=$(head -10 "$script" 2>/dev/null | grep -E "^#[^!]" | head -1 | sed 's/^#\s*//' | head -c 60)
  if [[ -z "$desc" ]]; then
    desc="(no description)"
  fi
  echo "$desc"
}

# ─────────────────────────────────────────────────────────────────────────────
# Commands
# ─────────────────────────────────────────────────────────────────────────────

cmd_list() {
  local filter="${1:-}"
  local show_all=false
  [[ "$filter" == "--all" ]] && show_all=true && filter=""

  echo ""
  echo -e "${BOLD}${CYAN}╔═══════════════════════════════════════════════════════════════╗${NC}"
  echo -e "${BOLD}${CYAN}║${NC}  ${BOLD}📋 SCRIPT REGISTRY${NC}  ${DIM}Prismatic Platform Scripts${NC}               ${BOLD}${CYAN}║${NC}"
  echo -e "${BOLD}${CYAN}╚═══════════════════════════════════════════════════════════════╝${NC}"
  echo ""

  # Collect scripts by category
  declare -A SCRIPTS_BY_CAT

  while IFS= read -r -d '' script; do
    # Skip self
    [[ "$script" == "$SCRIPT_DIR/scripts.sh" ]] && continue
    # Skip archived unless --all
    if ! $show_all && [[ "$script" == *"/archived"* ]]; then continue; fi

    local cat
    cat=$(categorize_script "$script")
    local name
    name=$(basename "$script")

    if [[ -z "$filter" ]] || [[ "$name" == *"$filter"* ]]; then
      SCRIPTS_BY_CAT[$cat]+="$script"$'\n'
    fi
  done < <(find "$SCRIPT_DIR" -name "*.sh" -type f -print0 2>/dev/null | sort -z)

  # Print by category
  for cat in quality deploy dev ci security verify analysis setup git utils; do
    local scripts="${SCRIPTS_BY_CAT[$cat]:-}"
    [[ -z "$scripts" ]] && continue

    local cat_label="${CATEGORIES[$cat]:-$cat}"
    echo -e "  ${BOLD}${cat_label}:${NC}"

    while IFS= read -r script; do
      [[ -z "$script" ]] && continue
      local name
      name=$(basename "$script" .sh)
      local desc
      desc=$(get_script_description "$script")

      # Color based on category
      local color="$NC"
      case "$cat" in
        quality) color="$GREEN" ;;
        deploy) color="$YELLOW" ;;
        security) color="$RED" ;;
        dev) color="$CYAN" ;;
        *) color="$BLUE" ;;
      esac

      printf "    ${color}%-28s${NC} ${DIM}%s${NC}\n" "$name" "$desc"
    done <<< "$scripts"
    echo ""
  done

  # Summary
  local total
  total=$(find "$SCRIPT_DIR" -name "*.sh" -type f 2>/dev/null | wc -l | tr -d ' ')
  echo -e "  ${DIM}Total: $total scripts${NC}"
  echo ""
  echo -e "  ${DIM}Usage: ./scripts/scripts.sh info <name>  - Show documentation${NC}"
  echo -e "  ${DIM}       ./scripts/scripts.sh run <name>   - Execute script${NC}"
  echo ""
}

cmd_search() {
  local term="$1"
  [[ -z "$term" ]] && { echo "Usage: scripts.sh search <term>" >&2; exit 1; }

  echo ""
  echo -e "${BOLD}Searching for: ${CYAN}$term${NC}"
  echo ""

  local found=0
  while IFS= read -r -d '' script; do
    local name
    name=$(basename "$script" .sh)
    local content
    content=$(head -30 "$script" 2>/dev/null || true)

    # Search in name and content
    if [[ "$name" == *"$term"* ]] || echo "$content" | grep -qi "$term"; then
      ((found++))
      local desc
      desc=$(get_script_description "$script")
      local cat
      cat=$(categorize_script "$script")
      local cat_label="${CATEGORIES[$cat]:-$cat}"

      echo -e "  ${GREEN}✓${NC} ${BOLD}$name${NC}"
      echo -e "    ${DIM}Category: $cat_label${NC}"
      echo -e "    ${DIM}$desc${NC}"
      echo -e "    ${DIM}Path: ${script#$PROJECT_ROOT/}${NC}"
      echo ""
    fi
  done < <(find "$SCRIPT_DIR" -name "*.sh" -type f -print0 2>/dev/null)

  if [[ $found -eq 0 ]]; then
    echo -e "  ${YELLOW}No scripts found matching '$term'${NC}"
  else
    echo -e "  ${DIM}Found $found script(s)${NC}"
  fi
  echo ""
}

cmd_info() {
  local name="$1"
  [[ -z "$name" ]] && { echo "Usage: scripts.sh info <script-name>" >&2; exit 1; }

  # Find script
  local script
  script=$(find "$SCRIPT_DIR" -name "${name}.sh" -o -name "$name" 2>/dev/null | head -1)

  if [[ -z "$script" ]] || [[ ! -f "$script" ]]; then
    echo -e "${RED}Script not found: $name${NC}" >&2
    echo "Try: ./scripts/scripts.sh search $name" >&2
    exit 1
  fi

  echo ""
  echo -e "${BOLD}${CYAN}╔═══════════════════════════════════════════════════════════════╗${NC}"
  echo -e "${BOLD}${CYAN}║${NC}  ${BOLD}📄 $(basename "$script")${NC}"
  echo -e "${BOLD}${CYAN}╚═══════════════════════════════════════════════════════════════╝${NC}"
  echo ""

  local cat
  cat=$(categorize_script "$script")
  echo -e "  ${BOLD}Category:${NC} ${CATEGORIES[$cat]:-$cat}"
  echo -e "  ${BOLD}Path:${NC}     ${script#$PROJECT_ROOT/}"
  echo -e "  ${BOLD}Size:${NC}     $(wc -l < "$script" | tr -d ' ') lines"
  echo ""

  # Show header documentation
  echo -e "  ${BOLD}Documentation:${NC}"
  echo -e "${DIM}"
  head -50 "$script" | grep "^#" | grep -v "^#!" | head -30 | sed 's/^#/  /'
  echo -e "${NC}"

  # Check if help flag exists
  if grep -q "\-\-help\|-h" "$script" 2>/dev/null; then
    echo -e "  ${DIM}Tip: Run with --help for full usage${NC}"
    echo ""
  fi
}

cmd_run() {
  local name="$1"
  shift || true
  local args=("$@")

  [[ -z "$name" ]] && { echo "Usage: scripts.sh run <script-name> [args...]" >&2; exit 1; }

  # Find script
  local script
  script=$(find "$SCRIPT_DIR" -name "${name}.sh" -o -name "$name" 2>/dev/null | head -1)

  if [[ -z "$script" ]] || [[ ! -f "$script" ]]; then
    echo -e "${RED}Script not found: $name${NC}" >&2
    exit 1
  fi

  echo -e "${DIM}Running: $script ${args[*]:-}${NC}"
  echo ""

  exec "$script" "${args[@]:-}"
}

cmd_stats() {
  echo ""
  echo -e "${BOLD}${CYAN}╔═══════════════════════════════════════════════════════════════╗${NC}"
  echo -e "${BOLD}${CYAN}║${NC}  ${BOLD}📊 SCRIPT STATISTICS${NC}                                         ${BOLD}${CYAN}║${NC}"
  echo -e "${BOLD}${CYAN}╚═══════════════════════════════════════════════════════════════╝${NC}"
  echo ""

  # Count by category using temp files (bash 3.2 compatible)
  local total=0
  local cat_quality=0 cat_deploy=0 cat_dev=0 cat_ci=0 cat_security=0
  local cat_verify=0 cat_analysis=0 cat_setup=0 cat_git=0 cat_utils=0

  while IFS= read -r script; do
    [[ -z "$script" ]] && continue
    [[ "$script" == *"/archived"* ]] && continue
    local cat
    cat=$(categorize_script "$script")
    ((total++)) || true
    case "$cat" in
      quality) ((cat_quality++)) || true ;;
      deploy) ((cat_deploy++)) || true ;;
      dev) ((cat_dev++)) || true ;;
      ci) ((cat_ci++)) || true ;;
      security) ((cat_security++)) || true ;;
      verify) ((cat_verify++)) || true ;;
      analysis) ((cat_analysis++)) || true ;;
      setup) ((cat_setup++)) || true ;;
      git) ((cat_git++)) || true ;;
      *) ((cat_utils++)) || true ;;
    esac
  done < <(find "$SCRIPT_DIR" -name "*.sh" -type f 2>/dev/null)

  echo -e "  ${BOLD}By Category:${NC}"
  [[ $cat_quality -gt 0 ]] && printf "    %-25s %3d scripts\n" "Quality & Testing:" "$cat_quality"
  [[ $cat_deploy -gt 0 ]] && printf "    %-25s %3d scripts\n" "Deployment & Release:" "$cat_deploy"
  [[ $cat_dev -gt 0 ]] && printf "    %-25s %3d scripts\n" "Development Tools:" "$cat_dev"
  [[ $cat_ci -gt 0 ]] && printf "    %-25s %3d scripts\n" "CI/CD Integration:" "$cat_ci"
  [[ $cat_security -gt 0 ]] && printf "    %-25s %3d scripts\n" "Security:" "$cat_security"
  [[ $cat_verify -gt 0 ]] && printf "    %-25s %3d scripts\n" "Verification:" "$cat_verify"
  [[ $cat_analysis -gt 0 ]] && printf "    %-25s %3d scripts\n" "Code Analysis:" "$cat_analysis"
  [[ $cat_setup -gt 0 ]] && printf "    %-25s %3d scripts\n" "Setup & Configuration:" "$cat_setup"
  [[ $cat_git -gt 0 ]] && printf "    %-25s %3d scripts\n" "Git Operations:" "$cat_git"
  [[ $cat_utils -gt 0 ]] && printf "    %-25s %3d scripts\n" "Utilities:" "$cat_utils"
  echo ""

  # Count by type
  local shell_scripts elixir_scripts python_scripts
  shell_scripts=$(find "$SCRIPT_DIR" -name "*.sh" -type f 2>/dev/null | wc -l | tr -d ' ')
  elixir_scripts=$(find "$SCRIPT_DIR" -name "*.exs" -type f 2>/dev/null | wc -l | tr -d ' ')
  python_scripts=$(find "$SCRIPT_DIR" -name "*.py" -type f 2>/dev/null | wc -l | tr -d ' ')

  echo -e "  ${BOLD}By Type:${NC}"
  echo "    Shell (.sh):     $shell_scripts"
  echo "    Elixir (.exs):   $elixir_scripts"
  echo "    Python (.py):    $python_scripts"
  echo ""

  # Total lines
  local total_lines
  total_lines=$(find "$SCRIPT_DIR" -name "*.sh" -type f -exec wc -l {} + 2>/dev/null | tail -1 | awk '{print $1}')
  echo -e "  ${BOLD}Total:${NC}"
  echo "    Scripts:         $((shell_scripts + elixir_scripts + python_scripts))"
  echo "    Lines of code:   ${total_lines:-0}"
  echo ""

  # Top 5 largest scripts
  echo -e "  ${BOLD}Largest Scripts:${NC}"
  find "$SCRIPT_DIR" -name "*.sh" -type f -exec wc -l {} + 2>/dev/null | sort -rn | head -6 | tail -5 | while read -r lines file; do
    [[ -z "$file" ]] && continue
    local name
    name=$(basename "$file")
    printf "    %-30s %5d lines\n" "$name" "$lines"
  done
  echo ""
}

cmd_help() {
  cat << 'EOF'
╔═══════════════════════════════════════════════════════════════════════════════╗
║  📋 scripts.sh - Script Discovery & Management                                 ║
╚═══════════════════════════════════════════════════════════════════════════════╝

COMMANDS:
  list [--all]           List all scripts by category (--all includes archived)
  search <term>          Search scripts by name or content
  info <script>          Show script documentation
  run <script> [args]    Execute a script by name
  stats                  Show script statistics
  help                   Show this help

EXAMPLES:
  # Discover what's available
  ./scripts/scripts.sh list

  # Find deployment scripts
  ./scripts/scripts.sh search deploy

  # Learn about a script
  ./scripts/scripts.sh info quality

  # Run a script
  ./scripts/scripts.sh run quality quick

CATEGORIES:
  quality     - Quality & Testing
  deploy      - Deployment & Release
  dev         - Development Tools
  ci          - CI/CD Integration
  security    - Security
  verify      - Verification
  analysis    - Code Analysis
  setup       - Setup & Configuration
  git         - Git Operations
  utils       - Utilities

EOF
  exit 0
}

# ─────────────────────────────────────────────────────────────────────────────
# Main
# ─────────────────────────────────────────────────────────────────────────────

main() {
  local cmd="${1:-list}"
  shift || true

  case "$cmd" in
    list|ls) cmd_list "$@" ;;
    search|find|s) cmd_search "$@" ;;
    info|show|i) cmd_info "$@" ;;
    run|exec|r) cmd_run "$@" ;;
    stats|stat) cmd_stats ;;
    help|-h|--help) cmd_help ;;
    *)
      # If command looks like a script name, try to run it
      if [[ -f "$SCRIPT_DIR/${cmd}.sh" ]] || [[ -f "$SCRIPT_DIR/$cmd" ]]; then
        cmd_run "$cmd" "$@"
      else
        echo "Unknown command: $cmd" >&2
        echo "Use 'help' for usage" >&2
        exit 1
      fi
      ;;
  esac
}

main "$@"
