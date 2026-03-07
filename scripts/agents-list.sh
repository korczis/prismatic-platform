#!/usr/bin/env bash
set -euo pipefail
# Fast agent registry browser
# Usage: ./scripts/agents-list.sh [OPTIONS]

set -Eeuo pipefail

AGENTS_DIR=".claude/agents"
COORDINATORS_DIR=".claude/agents/coordinators"
COMMANDOS_DIR=".claude/agents/commandos"

# Colors
BOLD="\033[1m"
DIM="\033[2m"
BLUE="\033[34m"
GREEN="\033[32m"
YELLOW="\033[33m"
CYAN="\033[36m"
RESET="\033[0m"

show_stats() {
  local total_agents=$(find "$AGENTS_DIR" -maxdepth 1 -name "*.md" ! -name "_*" ! -name "AGENT_REGISTRY.md" ! -name "FRONTMATTER*" ! -name "README.md" ! -name "QUICK_START*" ! -name "ARCHER_*" ! -name "ATOMIC_*" ! -name "GRANULAR_*" ! -name "MYCELIAL_*" ! -name "OPTIMIZATION_*" ! -name "OPTIMIZED_*" | wc -l | tr -d ' ')
  local coordinators=$(find "$COORDINATORS_DIR" -name "*.md" 2>/dev/null | wc -l | tr -d ' ')
  local commandos=$(find "$COMMANDOS_DIR" -name "*.md" 2>/dev/null | wc -l | tr -d ' ')
  local total=$((total_agents + coordinators + commandos))

  echo -e "${BOLD}🤖 Prismatic Agent Registry${RESET}"
  echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
  echo ""
  echo -e "${BOLD}📊 Total Agents: ${GREEN}${total}${RESET}"
  echo ""
  echo -e "  ${CYAN}Core Agents:${RESET}      ${total_agents}"
  echo -e "  ${BLUE}Coordinators:${RESET}     ${coordinators}"
  echo -e "  ${YELLOW}Commandos:${RESET}        ${commandos}"
  echo ""
}

list_agents() {
  local filter="${1:-}"

  echo -e "${BOLD}Core Agents:${RESET}"
  find "$AGENTS_DIR" -maxdepth 1 -name "*.md" \
    ! -name "_*" \
    ! -name "AGENT_REGISTRY.md" \
    ! -name "FRONTMATTER*" \
    ! -name "README.md" \
    ! -name "QUICK_START*" \
    ! -name "ARCHER_*" \
    ! -name "ATOMIC_*" \
    ! -name "GRANULAR_*" \
    ! -name "MYCELIAL_*" \
    ! -name "OPTIMIZATION_*" \
    ! -name "OPTIMIZED_*" \
    ! -name "registry.md" \
    -exec basename {} .md \; | \
    grep -i "${filter}" | \
    sort | \
    awk '{printf "  • %s\n", $0}'

  echo ""
  echo -e "${BOLD}Coordinators:${RESET}"
  find "$COORDINATORS_DIR" -name "*.md" 2>/dev/null -exec basename {} .md \; | \
    grep -i "${filter}" | \
    sort | \
    awk '{printf "  • %s\n", $0}'

  echo ""
  echo -e "${BOLD}Commandos:${RESET}"
  find "$COMMANDOS_DIR" -name "*.md" 2>/dev/null -exec basename {} .md \; | \
    grep -i "${filter}" | \
    sort | \
    awk '{printf "  • %s\n", $0}'
}

show_agent() {
  local agent_id="$1"
  local agent_file=""

  # Search in all locations
  if [[ -f "$AGENTS_DIR/${agent_id}.md" ]]; then
    agent_file="$AGENTS_DIR/${agent_id}.md"
  elif [[ -f "$COORDINATORS_DIR/${agent_id}.md" ]]; then
    agent_file="$COORDINATORS_DIR/${agent_id}.md"
  elif [[ -f "$COMMANDOS_DIR/${agent_id}.md" ]]; then
    agent_file="$COMMANDOS_DIR/${agent_id}.md"
  else
    echo -e "${BOLD}❌ Agent not found:${RESET} ${agent_id}" >&2
    echo ""
    echo "Try: ./scripts/agents-list.sh --search ${agent_id}"
    exit 1
  fi

  echo -e "${BOLD}🤖 Agent: ${GREEN}${agent_id}${RESET}"
  echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
  echo ""

  # Extract frontmatter
  if grep -q "^---$" "$agent_file"; then
    echo -e "${BOLD}Metadata:${RESET}"
    awk '/^---$/,/^---$/ {if (!/^---$/) print "  " $0}' "$agent_file"
    echo ""
  fi

  # Show first 30 lines after frontmatter
  echo -e "${BOLD}Description:${RESET}"
  awk '/^---$/,/^---$/ {next} {print}' "$agent_file" | head -30
  echo ""
  echo -e "${DIM}File: ${agent_file}${RESET}"
}

show_help() {
  cat << EOF
Usage: ./scripts/agents-list.sh [OPTIONS]

Fast agent registry browser for Prismatic Platform

OPTIONS:
  --stats              Show registry statistics only
  --list               List all agents (default)
  --search <query>     Search agents by name
  --id <agent_id>      Show specific agent details
  --czech              Filter Czech intelligence agents
  --osint              Filter OSINT agents
  --ui                 Filter UI/UX agents
  --help               Show this help message

EXAMPLES:
  ./scripts/agents-list.sh                    # List all agents
  ./scripts/agents-list.sh --stats            # Show statistics
  ./scripts/agents-list.sh --search czech     # Search for "czech"
  ./scripts/agents-list.sh --id px-core-expert  # Show specific agent
  ./scripts/agents-list.sh --czech            # Czech agents only
  ./scripts/agents-list.sh --osint            # OSINT agents only

EOF
}

# Parse arguments
case "${1:-}" in
  --stats)
    show_stats
    ;;
  --list)
    show_stats
    echo ""
    list_agents ""
    ;;
  --search)
    show_stats
    echo ""
    list_agents "${2:-}"
    ;;
  --id)
    if [[ -z "${2:-}" ]]; then
      echo "Error: --id requires an agent ID" >&2
      exit 1
    fi
    show_agent "$2"
    ;;
  --czech)
    show_stats
    echo ""
    list_agents "czech"
    ;;
  --osint)
    show_stats
    echo ""
    list_agents "osint\|intelligence"
    ;;
  --ui)
    show_stats
    echo ""
    list_agents "ui\|ux\|frontend\|liveview\|flowbite\|typography"
    ;;
  --help|-h)
    show_help
    ;;
  "")
    show_stats
    echo ""
    list_agents ""
    ;;
  *)
    echo "Unknown option: $1" >&2
    echo ""
    show_help
    exit 1
    ;;
esac
