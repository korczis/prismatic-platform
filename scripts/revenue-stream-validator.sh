#!/usr/bin/env bash
set -euo pipefail
# ═══════════════════════════════════════════════════════════════════════════════
# REVENUE STREAM VALIDATOR
# ═══════════════════════════════════════════════════════════════════════════════
#
# Validates that all work has clear path to revenue generation
# Blocks architect masturbation without business justification
#
# Usage: ./scripts/revenue-stream-validator.sh [task_description]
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
readonly REVENUE_LOG="$HOME/.revenue_validation_log"
readonly REVENUE_THRESHOLD=7  # Minimum score to pass (out of 10)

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

# ─────────────────────────────────────────────────────────────────────────────
# REVENUE VALIDATION FRAMEWORK
# ─────────────────────────────────────────────────────────────────────────────

validate_revenue_potential() {
  local task_description="$1"
  local validation_id="REV_$(date +%Y%m%d_%H%M%S)"

  header "REVENUE STREAM VALIDATION"

  echo -e "${C_BOLD}TASK:${C_RESET} $task_description"
  echo -e "${C_BOLD}VALIDATION ID:${C_RESET} $validation_id"
  echo ""

  # Revenue validation questions
  local customer_impact_score=0
  local monetization_score=0
  local timeline_score=0
  local competitive_score=0
  local technical_debt_score=0

  # Question 1: Customer Impact
  echo -e "${C_YELLOW}1. How does this directly benefit paying customers?${C_RESET}"
  echo "   a) Creates new revenue stream (10 pts)"
  echo "   b) Increases existing customer value/retention (8 pts)"
  echo "   c) Reduces customer acquisition cost (6 pts)"
  echo "   d) Improves customer satisfaction (4 pts)"
  echo "   e) Indirect customer benefit (2 pts)"
  echo "   f) No customer benefit (0 pts)"
  read -p "> Choice (a-f): " customer_choice

  case "$customer_choice" in
    a|A) customer_impact_score=10 ;;
    b|B) customer_impact_score=8 ;;
    c|C) customer_impact_score=6 ;;
    d|D) customer_impact_score=4 ;;
    e|E) customer_impact_score=2 ;;
    f|F) customer_impact_score=0 ;;
    *) customer_impact_score=0 ;;
  esac

  # Question 2: Monetization Path
  echo ""
  echo -e "${C_YELLOW}2. How quickly can this generate revenue?${C_RESET}"
  echo "   a) Immediate revenue (within 1 week) (10 pts)"
  echo "   b) Short-term revenue (within 1 month) (8 pts)"
  echo "   c) Medium-term revenue (within 3 months) (6 pts)"
  echo "   d) Long-term revenue (within 6 months) (4 pts)"
  echo "   e) Potential revenue (6+ months) (2 pts)"
  echo "   f) No clear revenue path (0 pts)"
  read -p "> Choice (a-f): " monetization_choice

  case "$monetization_choice" in
    a|A) monetization_score=10 ;;
    b|B) monetization_score=8 ;;
    c|C) monetization_score=6 ;;
    d|D) monetization_score=4 ;;
    e|E) monetization_score=2 ;;
    f|F) monetization_score=0 ;;
    *) monetization_score=0 ;;
  esac

  # Question 3: Time Investment vs Return
  echo ""
  echo -e "${C_YELLOW}3. Time investment required?${C_RESET}"
  echo "   a) Minutes to hours (10 pts)"
  echo "   b) 1-2 days maximum (8 pts)"
  echo "   c) 1 week maximum (6 pts)"
  echo "   d) 2-4 weeks (4 pts)"
  echo "   e) 1-2 months (2 pts)"
  echo "   f) More than 2 months (0 pts)"
  read -p "> Choice (a-f): " timeline_choice

  case "$timeline_choice" in
    a|A) timeline_score=10 ;;
    b|B) timeline_score=8 ;;
    c|C) timeline_score=6 ;;
    d|D) timeline_score=4 ;;
    e|E) timeline_score=2 ;;
    f|F) timeline_score=0 ;;
    *) timeline_score=0 ;;
  esac

  # Question 4: Competitive Advantage
  echo ""
  echo -e "${C_YELLOW}4. Does this create competitive advantage?${C_RESET}"
  echo "   a) Significant unique advantage (10 pts)"
  echo "   b) Moderate advantage (8 pts)"
  echo "   c) Small advantage (6 pts)"
  echo "   d) Parity with competitors (4 pts)"
  echo "   e) Behind competitors (2 pts)"
  echo "   f) No competitive relevance (0 pts)"
  read -p "> Choice (a-f): " competitive_choice

  case "$competitive_choice" in
    a|A) competitive_score=10 ;;
    b|B) competitive_score=8 ;;
    c|C) competitive_score=6 ;;
    d|D) competitive_score=4 ;;
    e|E) competitive_score=2 ;;
    f|F) competitive_score=0 ;;
    *) competitive_score=0 ;;
  esac

  # Question 5: Technical Debt vs Value
  echo ""
  echo -e "${C_YELLOW}5. What's the technical nature of this work?${C_RESET}"
  echo "   a) Customer-facing feature/product (10 pts)"
  echo "   b) Revenue-critical infrastructure (8 pts)"
  echo "   c) User experience improvement (6 pts)"
  echo "   d) Performance/security for customers (4 pts)"
  echo "   e) Internal tooling/optimization (2 pts)"
  echo "   f) Code refactoring/beautification (0 pts)"
  read -p "> Choice (a-f): " technical_choice

  case "$technical_choice" in
    a|A) technical_debt_score=10 ;;
    b|B) technical_debt_score=8 ;;
    c|C) technical_debt_score=6 ;;
    d|D) technical_debt_score=4 ;;
    e|E) technical_debt_score=2 ;;
    f|F) technical_debt_score=0 ;;
    *) technical_debt_score=0 ;;
  esac

  # Calculate total score
  local total_score=$(( (customer_impact_score + monetization_score + timeline_score + competitive_score + technical_debt_score) / 5 ))

  # Results
  echo ""
  header "REVENUE VALIDATION RESULTS"

  echo -e "${C_BOLD}SCORES:${C_RESET}"
  echo -e "  Customer Impact:     $customer_impact_score/10"
  echo -e "  Monetization Path:   $monetization_score/10"
  echo -e "  Time Investment:     $timeline_score/10"
  echo -e "  Competitive Advantage: $competitive_score/10"
  echo -e "  Technical Value:     $technical_debt_score/10"
  echo ""
  echo -e "${C_BOLD}TOTAL REVENUE SCORE: $total_score/10${C_RESET}"

  # Validation result
  local validation_result="FAILED"
  local recommendation="BLOCK"

  if (( total_score >= 9 )); then
    validation_result="EXCELLENT"
    recommendation="PROCEED IMMEDIATELY"
    echo -e "${C_GREEN}🚀 EXCELLENT: High revenue potential${C_RESET}"
  elif (( total_score >= REVENUE_THRESHOLD )); then
    validation_result="APPROVED"
    recommendation="PROCEED"
    echo -e "${C_GREEN}✓ APPROVED: Clear revenue path${C_RESET}"
  elif (( total_score >= 5 )); then
    validation_result="WARNING"
    recommendation="PROCEED WITH CAUTION"
    echo -e "${C_YELLOW}⚠ WARNING: Marginal revenue value${C_RESET}"
  else
    validation_result="FAILED"
    recommendation="BLOCK - ARCHITECT MASTURBATION DETECTED"
    echo -e "${C_RED}✗ FAILED: No clear revenue justification${C_RESET}"
  fi

  # Get additional justification
  echo ""
  echo -e "${C_YELLOW}Provide one-sentence business justification:${C_RESET}"
  read -p "> " business_justification

  # Log validation
  cat >> "$REVENUE_LOG" << EOF
---
VALIDATION_ID: $validation_id
TIMESTAMP: $(date -Iseconds)
TASK: $task_description
BUSINESS_JUSTIFICATION: $business_justification
SCORES:
  customer_impact: $customer_impact_score
  monetization: $monetization_score
  timeline: $timeline_score
  competitive: $competitive_score
  technical: $technical_debt_score
TOTAL_SCORE: $total_score
RESULT: $validation_result
RECOMMENDATION: $recommendation
STATUS: $(if (( total_score >= REVENUE_THRESHOLD )); then echo "APPROVED"; else echo "BLOCKED"; fi)
---
EOF

  echo ""
  echo -e "${C_BOLD}RECOMMENDATION: $recommendation${C_RESET}"

  if [[ "$validation_result" == "FAILED" ]]; then
    echo ""
    echo -e "${C_RED}This task appears to be architect masturbation without clear business value.${C_RESET}"
    echo -e "${C_YELLOW}Consider instead:${C_RESET}"
    echo "- Talk to customers about their problems"
    echo "- Build a minimum viable demo"
    echo "- Create pricing/sales materials"
    echo "- Validate market demand"
    echo "- Generate actual revenue"
    echo ""
    read -p "Do you still want to proceed? (y/N) " -n 1 -r
    echo
    if [[ ! $REPLY =~ ^[Yy]$ ]]; then
      echo "Task blocked. Focus on revenue-generating work."
      exit 1
    else
      echo "⚠ OVERRIDE: Proceeding against recommendation"
      echo "OVERRIDE: User proceeded against revenue validation" >> "$REVENUE_LOG"
    fi
  fi

  echo ""
  echo -e "${C_CYAN}Validation logged to: $REVENUE_LOG${C_RESET}"
}

# ─────────────────────────────────────────────────────────────────────────────
# REVENUE ANALYTICS
# ─────────────────────────────────────────────────────────────────────────────

show_revenue_analytics() {
  header "REVENUE STREAM ANALYTICS"

  if [[ ! -f "$REVENUE_LOG" ]]; then
    echo "No revenue validations recorded yet."
    return
  fi

  local total_validations=$(grep -c "VALIDATION_ID:" "$REVENUE_LOG")
  local approved_count=$(grep -c "STATUS: APPROVED" "$REVENUE_LOG")
  local blocked_count=$(grep -c "STATUS: BLOCKED" "$REVENUE_LOG")
  local avg_score=$(grep "TOTAL_SCORE:" "$REVENUE_LOG" | awk -F': ' '{sum += $2} END {if(NR > 0) print int(sum*10/NR)/10; else print "0"}')

  echo -e "${C_BOLD}Total Validations:${C_RESET} $total_validations"
  echo -e "${C_BOLD}Approved Tasks:${C_RESET} $approved_count ($( [ $total_validations -gt 0 ] && echo "$(( approved_count * 100 / total_validations ))" || echo "0")%)"
  echo -e "${C_BOLD}Blocked Tasks:${C_RESET} $blocked_count ($( [ $total_validations -gt 0 ] && echo "$(( blocked_count * 100 / total_validations ))" || echo "0")%)"
  echo -e "${C_BOLD}Average Score:${C_RESET} $avg_score/10"

  echo ""
  if (( approved_count * 100 / total_validations >= 80 )) 2>/dev/null; then
    echo -e "${C_GREEN}🎯 EXCELLENT: Strong revenue focus${C_RESET}"
  elif (( approved_count * 100 / total_validations >= 60 )) 2>/dev/null; then
    echo -e "${C_YELLOW}👍 GOOD: Mostly revenue-focused${C_RESET}"
  elif (( approved_count * 100 / total_validations >= 40 )) 2>/dev/null; then
    echo -e "${C_YELLOW}⚠ MIXED: Some architect tendencies${C_RESET}"
  else
    echo -e "${C_RED}💀 POOR: Strong architect addiction${C_RESET}"
  fi

  # Recent validations
  echo ""
  echo -e "${C_BOLD}RECENT VALIDATIONS:${C_RESET}"
  grep -B 8 -A 2 "STATUS:" "$REVENUE_LOG" | tail -n 30 | grep -E "(TASK:|TOTAL_SCORE:|STATUS:)" || echo "No recent validations."
}

# ─────────────────────────────────────────────────────────────────────────────
# MAIN
# ─────────────────────────────────────────────────────────────────────────────

show_help() {
  cat << 'EOF'
REVENUE STREAM VALIDATOR

Validates that all work has clear path to revenue generation.
Blocks architect masturbation without business justification.

USAGE:
  ./revenue-stream-validator.sh "Task description"  # Validate revenue potential
  ./revenue-stream-validator.sh --analytics         # Show validation analytics
  ./revenue-stream-validator.sh --help              # Show this help

EXAMPLES:
  ./revenue-stream-validator.sh "Add new feature to perimeter dashboard"
  ./revenue-stream-validator.sh "Refactor authentication system"
  ./revenue-stream-validator.sh "Create customer demo for OSINT tools"

SCORING CATEGORIES:
  - Customer Impact (0-10)
  - Monetization Path (0-10)
  - Time Investment (0-10)
  - Competitive Advantage (0-10)
  - Technical Value (0-10)

THRESHOLDS:
  9-10: Excellent revenue potential
  7-8:  Approved for execution
  5-6:  Warning - marginal value
  0-4:  Blocked - architect masturbation

Remember: If it doesn't generate revenue or reduce risk, it's probably
architect masturbation disguised as "improvement".
EOF
}

main() {
  case "${1:-}" in
    --analytics)  show_revenue_analytics ;;
    -h|--help)    show_help ;;
    "")           die "Usage: $0 \"Task description\" (use --help for more options)" ;;
    *)            validate_revenue_potential "$1" ;;
  esac
}

main "$@"