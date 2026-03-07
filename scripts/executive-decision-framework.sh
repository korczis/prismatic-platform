#!/usr/bin/env bash
set -euo pipefail
# ═══════════════════════════════════════════════════════════════════════════════
# EXECUTIVE DECISION FRAMEWORK
# ═══════════════════════════════════════════════════════════════════════════════
#
# Forces rapid executive decision-making with 90-second time limit
# Eliminates analysis paralysis and architecture addiction
#
# Usage: ./scripts/executive-decision-framework.sh "Decision to make"
#
# ═══════════════════════════════════════════════════════════════════════════════

set -Eeuo pipefail

readonly C_RED=$'\033[0;31m'
readonly C_GREEN=$'\033[0;32m'
readonly C_YELLOW=$'\033[1;33m'
readonly C_CYAN=$'\033[0;36m'
readonly C_BOLD=$'\033[1m'
readonly C_RESET=$'\033[0m'

# Configuration
readonly DECISION_TIMEOUT=90  # 90 seconds maximum
readonly DECISION_LOG="$HOME/.executive_decision_log"

# ─────────────────────────────────────────────────────────────────────────────
# UTILITY FUNCTIONS
# ─────────────────────────────────────────────────────────────────────────────

log()      { echo -e "${C_CYAN}▸${C_RESET} $1"; }
log_ok()   { echo -e "${C_GREEN}✓${C_RESET} $1"; }
log_warn() { echo -e "${C_YELLOW}⚠${C_RESET} $1"; }
log_err()  { echo -e "${C_RED}✗${C_RESET} $1"; }

die() { log_err "$1"; exit "${2:-1}"; }

header() {
  echo ""
  echo -e "${C_BOLD}${C_CYAN}═══ $1 ═══${C_RESET}"
  echo ""
}

# Countdown timer with visual feedback
countdown() {
  local seconds=$1
  local message="${2:-Deciding...}"

  while [ $seconds -gt 0 ]; do
    printf "\r${C_YELLOW}⏱ %s %02d seconds remaining${C_RESET}" "$message" $seconds
    sleep 1
    ((seconds--))
  done
  printf "\r${C_RED}⏱ TIME'S UP!${C_RESET}                    \n"
}

# ─────────────────────────────────────────────────────────────────────────────
# EXECUTIVE DECISION PROCESS
# ─────────────────────────────────────────────────────────────────────────────

executive_decision() {
  local decision_topic="$1"
  local start_time=$(date +%s)
  local decision_id="DEC_$(date +%Y%m%d_%H%M%S)"

  header "EXECUTIVE DECISION FRAMEWORK"

  echo -e "${C_BOLD}DECISION:${C_RESET} $decision_topic"
  echo -e "${C_BOLD}TIME LIMIT:${C_RESET} 90 seconds"
  echo -e "${C_BOLD}DECISION ID:${C_RESET} $decision_id"
  echo ""

  # Start countdown in background
  countdown $DECISION_TIMEOUT "Making decision..." &
  local countdown_pid=$!

  # Decision template
  local options=""
  local revenue_impact=""
  local risk_level=""
  local decision=""
  local justification=""

  echo -e "${C_YELLOW}1. What are your options? (max 3)${C_RESET}"
  read -t $DECISION_TIMEOUT -p "> Option 1: " option1 || { kill $countdown_pid 2>/dev/null; die "TIMEOUT: Decision not made within 90 seconds"; }
  read -t $((DECISION_TIMEOUT - $(( $(date +%s) - start_time )))) -p "> Option 2: " option2 || option2=""
  read -t $((DECISION_TIMEOUT - $(( $(date +%s) - start_time )))) -p "> Option 3: " option3 || option3=""

  echo -e "${C_YELLOW}2. Revenue impact (none/low/medium/high):${C_RESET}"
  read -t $((DECISION_TIMEOUT - $(( $(date +%s) - start_time )))) -p "> " revenue_impact || { kill $countdown_pid 2>/dev/null; die "TIMEOUT"; }

  echo -e "${C_YELLOW}3. Risk level (low/medium/high/extreme):${C_RESET}"
  read -t $((DECISION_TIMEOUT - $(( $(date +%s) - start_time )))) -p "> " risk_level || { kill $countdown_pid 2>/dev/null; die "TIMEOUT"; }

  echo -e "${C_YELLOW}4. YOUR DECISION (pick option 1, 2, 3, or other):${C_RESET}"
  read -t $((DECISION_TIMEOUT - $(( $(date +%s) - start_time )))) -p "> " decision || { kill $countdown_pid 2>/dev/null; die "TIMEOUT"; }

  echo -e "${C_YELLOW}5. One-sentence justification:${C_RESET}"
  read -t $((DECISION_TIMEOUT - $(( $(date +%s) - start_time )))) -p "> " justification || { kill $countdown_pid 2>/dev/null; die "TIMEOUT"; }

  # Stop countdown
  kill $countdown_pid 2>/dev/null || true
  wait $countdown_pid 2>/dev/null || true

  local end_time=$(date +%s)
  local decision_time=$(( end_time - start_time ))

  # Decision complete
  echo ""
  header "DECISION RECORDED"

  echo -e "${C_BOLD}DECISION:${C_RESET} $decision"
  echo -e "${C_BOLD}JUSTIFICATION:${C_RESET} $justification"
  echo -e "${C_BOLD}REVENUE IMPACT:${C_RESET} $revenue_impact"
  echo -e "${C_BOLD}RISK LEVEL:${C_RESET} $risk_level"
  echo -e "${C_BOLD}TIME TAKEN:${C_RESET} ${decision_time}s / 90s"

  # Grade the decision speed
  local grade="F"
  if (( decision_time <= 30 )); then
    grade="A+ (EXECUTIVE)"
    echo -e "${C_GREEN}🏆 EXCELLENT: True executive speed${C_RESET}"
  elif (( decision_time <= 60 )); then
    grade="B (GOOD)"
    echo -e "${C_YELLOW}👍 GOOD: Reasonable decision speed${C_RESET}"
  elif (( decision_time <= 90 )); then
    grade="C (SLOW)"
    echo -e "${C_YELLOW}⚠ SLOW: Approaching analysis paralysis${C_RESET}"
  else
    grade="F (TIMEOUT)"
    echo -e "${C_RED}💀 FAILED: Analysis paralysis detected${C_RESET}"
  fi

  # Log the decision
  cat >> "$DECISION_LOG" << EOF
---
DECISION_ID: $decision_id
TIMESTAMP: $(date -Iseconds)
TOPIC: $decision_topic
OPTIONS:
  1: $option1
  2: $option2
  3: $option3
DECISION: $decision
JUSTIFICATION: $justification
REVENUE_IMPACT: $revenue_impact
RISK_LEVEL: $risk_level
TIME_TAKEN: ${decision_time}s
GRADE: $grade
STATUS: recorded
---
EOF

  echo ""
  echo -e "${C_CYAN}Decision logged to: $DECISION_LOG${C_RESET}"

  # Immediate action requirement
  echo ""
  echo -e "${C_BOLD}${C_RED}IMMEDIATE ACTION REQUIRED:${C_RESET}"
  echo -e "${C_YELLOW}What is your FIRST ACTION to implement this decision?${C_RESET}"
  read -p "> " first_action

  echo -e "${C_YELLOW}When will you complete this action? (deadline)${C_RESET}"
  read -p "> " deadline

  echo ""
  echo -e "${C_GREEN}✓ FIRST ACTION:${C_RESET} $first_action"
  echo -e "${C_GREEN}✓ DEADLINE:${C_RESET} $deadline"

  # Add to decision log
  cat >> "$DECISION_LOG" << EOF
FIRST_ACTION: $first_action
DEADLINE: $deadline
EXECUTION_STATUS: committed
EOF

  echo ""
  echo -e "${C_BOLD}Decision complete. Now EXECUTE.${C_RESET}"
}

# ─────────────────────────────────────────────────────────────────────────────
# DECISION TRACKING
# ─────────────────────────────────────────────────────────────────────────────

show_recent_decisions() {
  header "RECENT EXECUTIVE DECISIONS"

  if [[ ! -f "$DECISION_LOG" ]]; then
    echo "No decisions recorded yet."
    return
  fi

  # Show last 5 decisions
  tail -n 100 "$DECISION_LOG" | grep -B 15 "EXECUTION_STATUS" | tail -n 80 || echo "No recent decisions found."
}

decision_analytics() {
  header "EXECUTIVE DECISION ANALYTICS"

  if [[ ! -f "$DECISION_LOG" ]]; then
    echo "No decisions to analyze."
    return
  fi

  local total_decisions=$(grep -c "DECISION_ID:" "$DECISION_LOG")
  local avg_time=$(grep "TIME_TAKEN:" "$DECISION_LOG" | awk -F': ' '{sum += $2; gsub(/s/, "", $2)} END {if(NR > 0) print int(sum/NR) "s"; else print "0s"}')
  local excellent_count=$(grep -c "A+ (EXECUTIVE)" "$DECISION_LOG")
  local timeout_count=$(grep -c "F (TIMEOUT)" "$DECISION_LOG")

  echo -e "${C_BOLD}Total Decisions:${C_RESET} $total_decisions"
  echo -e "${C_BOLD}Average Time:${C_RESET} $avg_time"
  echo -e "${C_BOLD}Excellent Decisions:${C_RESET} $excellent_count ($( [ $total_decisions -gt 0 ] && echo "$(( excellent_count * 100 / total_decisions ))" || echo "0")%)"
  echo -e "${C_BOLD}Timeouts (Failures):${C_RESET} $timeout_count ($( [ $total_decisions -gt 0 ] && echo "$(( timeout_count * 100 / total_decisions ))" || echo "0")%)"

  # Executive score
  local executive_score=0
  if [[ $total_decisions -gt 0 ]]; then
    executive_score=$(( (excellent_count * 10 - timeout_count * 5) / total_decisions ))
    if (( executive_score < 0 )); then executive_score=0; fi
  fi

  echo ""
  echo -e "${C_BOLD}EXECUTIVE DECISION SCORE: ${executive_score}/10${C_RESET}"

  if (( executive_score >= 8 )); then
    echo -e "${C_GREEN}🏆 EXECUTIVE EXCELLENCE${C_RESET}"
  elif (( executive_score >= 6 )); then
    echo -e "${C_YELLOW}👍 GOOD EXECUTIVE PROGRESS${C_RESET}"
  elif (( executive_score >= 4 )); then
    echo -e "${C_YELLOW}⚠ NEEDS IMPROVEMENT${C_RESET}"
  else
    echo -e "${C_RED}💀 ARCHITECT PARALYSIS DETECTED${C_RESET}"
  fi
}

# ─────────────────────────────────────────────────────────────────────────────
# MAIN
# ─────────────────────────────────────────────────────────────────────────────

show_help() {
  cat << 'EOF'
EXECUTIVE DECISION FRAMEWORK

Forces rapid, accountable decision-making with 90-second time limit.
Eliminates analysis paralysis and architect overthinking.

USAGE:
  ./executive-decision-framework.sh "Decision topic"  # Make a decision
  ./executive-decision-framework.sh --recent          # Show recent decisions
  ./executive-decision-framework.sh --analytics       # Show decision analytics
  ./executive-decision-framework.sh --help            # Show this help

EXAMPLES:
  ./executive-decision-framework.sh "Which customer segment to target first"
  ./executive-decision-framework.sh "Pricing model for Prismatic Perimeter"
  ./executive-decision-framework.sh "Should we build feature X or Y"

SCORING:
  A+ (≤30s): Executive excellence
  B  (≤60s): Good decision speed
  C  (≤90s): Slow but acceptable
  F  (>90s): Analysis paralysis failure

Remember: Perfect decisions don't exist. Fast decisions with execution beat
slow decisions with perfection.
EOF
}

main() {
  case "${1:-}" in
    --recent)     show_recent_decisions ;;
    --analytics)  decision_analytics ;;
    -h|--help)    show_help ;;
    "")           die "Usage: $0 \"Decision topic\" (use --help for more options)" ;;
    *)            executive_decision "$1" ;;
  esac
}

main "$@"