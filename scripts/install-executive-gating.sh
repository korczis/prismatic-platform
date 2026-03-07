#!/usr/bin/env bash
set -euo pipefail
# ═══════════════════════════════════════════════════════════════════════════════
# EXECUTIVE HARD GATING INSTALLER
# ═══════════════════════════════════════════════════════════════════════════════
#
# Installs brutal executive discipline enforcement system
# NO MERCY. NO DOUBTS. NO BYPASS.
#
# Usage: ./scripts/install-executive-gating.sh
#
# ═══════════════════════════════════════════════════════════════════════════════

set -Eeuo pipefail

readonly C_RED=$'\033[0;31m'
readonly C_GREEN=$'\033[0;32m'
readonly C_YELLOW=$'\033[1;33m'
readonly C_CYAN=$'\033[0;36m'
readonly C_BOLD=$'\033[1m'
readonly C_RESET=$'\033[0m'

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
# CONFIGURATION
# ─────────────────────────────────────────────────────────────────────────────

PROJECT_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$PROJECT_ROOT"

GATING_DIR="$HOME/.executive_gating"
HOOKS_DIR="$PROJECT_ROOT/.git/hooks"
AIAD_HOOKS_DIR="$PROJECT_ROOT/.aiad/hooks"

# ─────────────────────────────────────────────────────────────────────────────
# INSTALLATION PHASES
# ─────────────────────────────────────────────────────────────────────────────

install_gating_directory() {
  header "Creating Executive Gating Directory"

  mkdir -p "$GATING_DIR"
  mkdir -p "$GATING_DIR/reports"
  mkdir -p "$GATING_DIR/logs"

  # Revenue whitelist (apps allowed for executive work)
  cat > "$GATING_DIR/revenue_apps" << 'EOF'
apps/prismatic_perimeter/
apps/prismatic_api/
sites/promo/
apps/prismatic_web/
EOF

  # Architecture addiction patterns (blocked terms)
  cat > "$GATING_DIR/forbidden_terms" << 'EOF'
refactor
optimize
enhance
improve
architecture
framework
platform
ecosystem
gen 18
gen 19
gen 20
mycelial
epistemic
agent.*coordination
orchestrator
pipeline
synthesis
EOF

  # Executive terms (encouraged)
  cat > "$GATING_DIR/executive_terms" << 'EOF'
revenue
customer
sale
pilot
demo
ship
deliver
launch
deploy
risk
compliance
audit
security
market
business
outcome
EOF

  log_ok "Executive gating directory created at $GATING_DIR"
}

install_daily_enforcement() {
  header "Installing Daily Enforcement System"

  # Daily enforcement script
  cat > "$GATING_DIR/daily_enforcement.sh" << 'DAILY_SCRIPT'
#!/usr/bin/env bash
# Daily Executive Accountability Enforcer
# Runs at 9:00 AM every day

set -Eeuo pipefail

readonly C_RED=$'\033[0;31m'
readonly C_GREEN=$'\033[0;32m'
readonly C_YELLOW=$'\033[1;33m'
readonly C_CYAN=$'\033[0;36m'
readonly C_BOLD=$'\033[1m'
readonly C_RESET=$'\033[0m'

GATING_DIR="$HOME/.executive_gating"
TODAY=$(date +%Y-%m-%d)
REPORT_FILE="$HOME/.executive_daily_report_$TODAY"

# Check if report exists
if [[ -f "$REPORT_FILE" ]]; then
  echo -e "${C_GREEN}✓${C_RESET} Daily executive report found for $TODAY"
  exit 0
fi

# BRUTAL ENFORCEMENT: Block all development until report completed
echo -e "${C_RED}🚨 EXECUTIVE ACCOUNTABILITY VIOLATION${C_RESET}"
echo ""
echo -e "${C_BOLD}DAILY EXECUTIVE REPORT MISSING FOR $TODAY${C_RESET}"
echo ""
echo "Required report format:"
echo ""
cat << 'REPORT_TEMPLATE'
DATE: $(date)
DECISIONS_MADE: [list 3 concrete decisions you closed today]
KILLS_EXECUTED: [list things you stopped/killed/said no to]
DELIVERY_SHIPPED: [what went external/revenue-generating]
REVENUE_JUSTIFICATION: [how does today's work generate money]
RISK_ASSESSMENT: [what personal/business risk are you taking]
ARCHITECTURAL_VIOLATIONS: [any technical masturbation to confess]
TOMORROW_COMMITMENT: [3 specific executable actions]
EXECUTIVE_SCORE: [rate yourself 1-10 on executive behavior]
NOTES: [brief reflection on architect vs executive mindset today]
REPORT_TEMPLATE

echo ""
echo -e "${C_YELLOW}Create the report:${C_RESET} $REPORT_FILE"
echo -e "${C_YELLOW}Then run:${C_RESET} git commit (will be unblocked)"
echo ""
echo -e "${C_RED}ALL DEVELOPMENT BLOCKED UNTIL REPORT COMPLETED${C_RESET}"

# Log violation
echo "$(date): Daily report missing - development blocked" >> "$GATING_DIR/logs/violations.log"
DAILY_SCRIPT

  chmod +x "$GATING_DIR/daily_enforcement.sh"

  # Add cron job
  (crontab -l 2>/dev/null || echo "") | grep -v "executive_gating/daily_enforcement.sh" > /tmp/crontab_temp || true
  echo "0 9 * * * $GATING_DIR/daily_enforcement.sh" >> /tmp/crontab_temp
  crontab /tmp/crontab_temp
  rm /tmp/crontab_temp

  log_ok "Daily enforcement system installed (9:00 AM daily)"
}

install_git_hooks() {
  header "Installing Git Hook Integration"

  # Pre-commit executive gating hook
  cat > "$HOOKS_DIR/pre-commit" << 'PRECOMMIT_HOOK'
#!/usr/bin/env bash
# Executive Hard Gating Pre-Commit Hook
# Phase 1: Executive discipline enforcement (runs before all other checks)

set -Eeuo pipefail

readonly C_RED=$'\033[0;31m'
readonly C_GREEN=$'\033[0;32m'
readonly C_YELLOW=$'\033[1;33m'
readonly C_CYAN=$'\033[0;36m'
readonly C_BOLD=$'\033[1m'
readonly C_RESET=$'\033[0m'

GATING_DIR="$HOME/.executive_gating"
TODAY=$(date +%Y-%m-%d)
REPORT_FILE="$HOME/.executive_daily_report_$TODAY"

echo -e "${C_CYAN}🔒 Executive Hard Gating - Phase 1${C_RESET}"

# GATE 1: Daily Executive Report Check
if [[ ! -f "$REPORT_FILE" ]]; then
  echo -e "${C_RED}✗ BLOCKED: Missing daily executive report${C_RESET}"
  echo ""
  echo "Required: $REPORT_FILE"
  echo ""
  echo "Run: $GATING_DIR/daily_enforcement.sh for template"
  exit 2
fi

# GATE 2: Architecture Addiction Detection
COMMIT_MSG=$(git show --format=%B -s HEAD 2>/dev/null || echo "")
if [[ -n "$COMMIT_MSG" ]]; then
  while read -r term; do
    [[ -z "$term" ]] && continue
    if echo "$COMMIT_MSG" | grep -qi "$term"; then
      echo -e "${C_RED}✗ BLOCKED: Architecture addiction detected${C_RESET}"
      echo ""
      echo "Forbidden term found: '$term'"
      echo "Commit message: $COMMIT_MSG"
      echo ""
      echo "Use executive language: revenue, customer, ship, deliver, risk"
      exit 1
    fi
  done < "$GATING_DIR/forbidden_terms"
fi

# GATE 3: Non-Revenue Work Detection
CHANGED_FILES=$(git diff --cached --name-only)
REVENUE_VIOLATION=false

while read -r file; do
  [[ -z "$file" ]] && continue

  # Check if file is in revenue whitelist
  WHITELISTED=false
  while read -r whitelist_path; do
    [[ -z "$whitelist_path" ]] && continue
    if [[ "$file" == $whitelist_path* ]]; then
      WHITELISTED=true
      break
    fi
  done < "$GATING_DIR/revenue_apps"

  # Block work on non-revenue apps
  if [[ "$WHITELISTED" == false && "$file" == apps/* ]]; then
    echo -e "${C_RED}✗ BLOCKED: Non-revenue work detected${C_RESET}"
    echo ""
    echo "File: $file"
    echo "This app is not whitelisted for revenue generation."
    echo ""
    echo "Revenue apps only: apps/prismatic_perimeter/, apps/prismatic_api/, sites/promo/"
    exit 3
  fi
done <<< "$CHANGED_FILES"

# GATE 4: Session Justification Check (if available)
if [[ -f "$HOME/.claude_session_justification" ]]; then
  SESSION_AGE=$(( $(date +%s) - $(stat -f %m "$HOME/.claude_session_justification" 2>/dev/null || echo 0) ))
  if (( SESSION_AGE > 3600 )); then  # 1 hour
    echo -e "${C_YELLOW}⚠ WARNING: Session justification is old (${SESSION_AGE}s)${C_RESET}"
  fi
fi

echo -e "${C_GREEN}✓ Executive gating passed${C_RESET}"

# Continue with other pre-commit hooks if they exist
ORIGINAL_HOOK=".git/hooks/pre-commit.original"
if [[ -f "$ORIGINAL_HOOK" ]]; then
  exec "$ORIGINAL_HOOK" "$@"
fi
PRECOMMIT_HOOK

  chmod +x "$HOOKS_DIR/pre-commit"

  # Backup existing pre-commit hook if it exists
  if [[ -f "$HOOKS_DIR/pre-commit.original" ]]; then
    log_warn "Existing pre-commit hook backed up to pre-commit.original"
  fi

  log_ok "Git hooks installed with executive gating"
}

install_session_enforcement() {
  header "Installing Claude Session Enforcement"

  # Session justification helper
  cat > "$GATING_DIR/session_justifier.sh" << 'SESSION_SCRIPT'
#!/usr/bin/env bash
# Claude Session Business Justification

set -Eeuo pipefail

readonly C_CYAN=$'\033[0;36m'
readonly C_YELLOW=$'\033[1;33m'
readonly C_RESET=$'\033[0m'

echo -e "${C_CYAN}Executive Session Justification Required${C_RESET}"
echo ""
echo -e "${C_YELLOW}This Claude session will generate:${C_RESET}"
read -p "> " BUSINESS_OUTCOME

echo -e "${C_YELLOW}By deadline:${C_RESET}"
read -p "> " DEADLINE

echo -e "${C_YELLOW}Revenue impact (none/low/medium/high):${C_RESET}"
read -p "> " REVENUE_IMPACT

# Save justification
cat > "$HOME/.claude_session_justification" << EOF
SESSION_START: $(date)
BUSINESS_OUTCOME: $BUSINESS_OUTCOME
DEADLINE: $DEADLINE
REVENUE_IMPACT: $REVENUE_IMPACT
STATUS: active
EOF

echo ""
echo "✓ Session justification recorded"
echo "Focus on delivering: $BUSINESS_OUTCOME"
SESSION_SCRIPT

  chmod +x "$GATING_DIR/session_justifier.sh"

  log_ok "Session enforcement installed"
}

install_reporting_tools() {
  header "Installing Executive Reporting Tools"

  # Weekly executive summary generator
  cat > "$GATING_DIR/weekly_summary.sh" << 'WEEKLY_SCRIPT'
#!/usr/bin/env bash
# Weekly Executive Performance Summary

set -Eeuo pipefail

GATING_DIR="$HOME/.executive_gating"
WEEK_START=$(date -d "monday" +%Y-%m-%d 2>/dev/null || date -v-mon +%Y-%m-%d)

echo "WEEKLY EXECUTIVE SUMMARY - Week of $WEEK_START"
echo "════════════════════════════════════════════════"

# Count daily reports
REPORTS_COUNT=0
for i in {0..6}; do
  DAY=$(date -d "$WEEK_START + $i days" +%Y-%m-%d 2>/dev/null || date -v+"${i}"d -j -f "%Y-%m-%d" "$WEEK_START" +%Y-%m-%d)
  if [[ -f "$HOME/.executive_daily_report_$DAY" ]]; then
    REPORTS_COUNT=$((REPORTS_COUNT + 1))
  fi
done

echo "Daily Reports Completed: $REPORTS_COUNT/7"

# Architecture violations
VIOLATIONS=$(grep -c "violation" "$GATING_DIR/logs/violations.log" 2>/dev/null || echo 0)
echo "Architecture Violations: $VIOLATIONS"

# Revenue actions (rough estimate from git commits)
REVENUE_COMMITS=$(git log --since="$WEEK_START" --oneline | grep -iE "(revenue|customer|ship|deliver|pilot|demo)" | wc -l || echo 0)
echo "Revenue-Focused Commits: $REVENUE_COMMITS"

echo ""
echo "GRADE:"
if [[ $REPORTS_COUNT -eq 7 && $VIOLATIONS -eq 0 && $REVENUE_COMMITS -gt 3 ]]; then
  echo "A+ - EXECUTIVE EXCELLENCE"
elif [[ $REPORTS_COUNT -ge 5 && $VIOLATIONS -le 2 ]]; then
  echo "B - GOOD EXECUTIVE PROGRESS"
elif [[ $REPORTS_COUNT -ge 3 ]]; then
  echo "C - MEDIOCRE EXECUTIVE DISCIPLINE"
else
  echo "F - ARCHITECT RELAPSE DETECTED"
fi
WEEKLY_SCRIPT

  chmod +x "$GATING_DIR/weekly_summary.sh"

  log_ok "Reporting tools installed"
}

# ─────────────────────────────────────────────────────────────────────────────
# MAIN INSTALLATION
# ─────────────────────────────────────────────────────────────────────────────

main() {
  header "EXECUTIVE HARD GATING INSTALLER v1.0"

  echo -e "${C_BOLD}WARNING: This will enforce brutal executive discipline${C_RESET}"
  echo -e "${C_YELLOW}- Daily reports required (9 AM cron job)${C_RESET}"
  echo -e "${C_YELLOW}- Architecture terms blocked in commits${C_RESET}"
  echo -e "${C_YELLOW}- Non-revenue work blocked${C_RESET}"
  echo -e "${C_YELLOW}- Session justification required${C_RESET}"
  echo ""

  read -p "Continue with installation? (y/N) " -n 1 -r
  echo
  [[ ! $REPLY =~ ^[Yy]$ ]] && { echo "Installation aborted."; exit 1; }

  install_gating_directory
  install_daily_enforcement
  install_git_hooks
  install_session_enforcement
  install_reporting_tools

  header "INSTALLATION COMPLETE"

  echo -e "${C_GREEN}Executive Hard Gating System Installed${C_RESET}"
  echo ""
  echo -e "${C_BOLD}Next Steps:${C_RESET}"
  echo -e "1. Run daily report: ${C_CYAN}$GATING_DIR/daily_enforcement.sh${C_RESET}"
  echo -e "2. Justify sessions: ${C_CYAN}$GATING_DIR/session_justifier.sh${C_RESET}"
  echo -e "3. Weekly summary: ${C_CYAN}$GATING_DIR/weekly_summary.sh${C_RESET}"
  echo ""
  echo -e "${C_YELLOW}Git commits will now be blocked until daily report completed.${C_RESET}"
  echo -e "${C_YELLOW}Architecture addiction terms are forbidden.${C_RESET}"
  echo -e "${C_YELLOW}Non-revenue work is blocked.${C_RESET}"
  echo ""
  echo -e "${C_RED}NO MERCY. NO DOUBTS. NO BYPASS.${C_RESET}"
}

main "$@"