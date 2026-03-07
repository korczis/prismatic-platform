#!/usr/bin/env bash
set -euo pipefail
# ═══════════════════════════════════════════════════════════════════════════════
# ACTIVATE EXECUTIVE MODE
# ═══════════════════════════════════════════════════════════════════════════════
#
# Master activation script for complete executive transformation system
# Integrates all enforcement mechanisms into a single command
#
# Usage: ./scripts/activate-executive-mode.sh
#
# ═══════════════════════════════════════════════════════════════════════════════

set -Eeuo pipefail

readonly C_RED=$'\033[0;31m'
readonly C_GREEN=$'\033[0;32m'
readonly C_YELLOW=$'\033[1;33m'
readonly C_CYAN=$'\033[0;36m'
readonly C_BOLD=$'\033[1m'
readonly C_RESET=$'\033[0m'

PROJECT_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$PROJECT_ROOT"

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
# EXECUTIVE MODE ACTIVATION
# ─────────────────────────────────────────────────────────────────────────────

show_executive_warning() {
  clear
  header "⚠ EXECUTIVE MODE ACTIVATION WARNING"

  cat << 'EOF'
┌─────────────────────────────────────────────────────────────────┐
│                         DANGER ZONE                            │
│                                                                 │
│  You are about to activate BRUTAL EXECUTIVE DISCIPLINE MODE    │
│                                                                 │
│  This will enforce:                                             │
│  • Daily accountability reports (9 AM cron job)                │
│  • Architecture addiction blocking                             │
│  • Revenue justification requirements                          │
│  • 90-second decision time limits                              │
│  • Non-revenue work blocking                                   │
│  • Session business justification                              │
│                                                                 │
│  NO MERCY. NO DOUBTS. NO BYPASS.                               │
└─────────────────────────────────────────────────────────────────┘
EOF

  echo ""
  echo -e "${C_RED}This system will fundamentally change your development workflow.${C_RESET}"
  echo -e "${C_YELLOW}You will be forced to justify EVERY action in business terms.${C_RESET}"
  echo -e "${C_YELLOW}Technical masturbation will be automatically blocked.${C_RESET}"
  echo ""

  read -p "Do you commit to executive transformation? (type 'EXECUTE' to proceed): " commitment
  [[ "$commitment" != "EXECUTE" ]] && { echo "Activation aborted. Commitment required."; exit 1; }
}

install_all_systems() {
  header "INSTALLING EXECUTIVE ENFORCEMENT SYSTEMS"

  # Install hard gating system
  log "Installing hard gating system..."
  ./scripts/install-executive-gating.sh --auto-confirm || die "Failed to install hard gating system"
  log_ok "Hard gating system installed"

  # Test executive decision framework
  log "Testing executive decision framework..."
  [[ -x ./scripts/executive-decision-framework.sh ]] || die "Executive decision framework not executable"
  log_ok "Executive decision framework ready"

  # Test revenue stream validator
  log "Testing revenue stream validator..."
  [[ -x ./scripts/revenue-stream-validator.sh ]] || die "Revenue stream validator not executable"
  log_ok "Revenue stream validator ready"

  # Create executive profile
  log "Creating executive profile..."
  cat > "$HOME/.executive_profile" << 'PROFILE'
# Executive Mode Profile
EXECUTIVE_MODE=true
EXECUTIVE_START_DATE=$(date -Iseconds)
DAILY_REPORTS_REQUIRED=true
ARCHITECTURE_BLOCKING=true
REVENUE_VALIDATION=true
SESSION_JUSTIFICATION=true

# Aliases for executive tools
alias decide='./scripts/executive-decision-framework.sh'
alias validate='./scripts/revenue-stream-validator.sh'
alias report='$HOME/.executive_gating/daily_enforcement.sh'
alias summary='$HOME/.executive_gating/weekly_summary.sh'
alias justify='$HOME/.executive_gating/session_justifier.sh'

# Executive mindset reminders
export PS1="\[\033[1;31m\][EXEC]\[\033[0m\] \u@\h:\w$ "
PROFILE

  log_ok "Executive profile created"

  # Create shortcuts
  mkdir -p "$HOME/.local/bin"

  # Decision shortcut
  cat > "$HOME/.local/bin/decide" << 'DECIDE'
#!/bin/bash
exec $HOME/dev/prismatic-platform/scripts/executive-decision-framework.sh "$@"
DECIDE
  chmod +x "$HOME/.local/bin/decide"

  # Revenue validation shortcut
  cat > "$HOME/.local/bin/validate" << 'VALIDATE'
#!/bin/bash
exec $HOME/dev/prismatic-platform/scripts/revenue-stream-validator.sh "$@"
VALIDATE
  chmod +x "$HOME/.local/bin/validate"

  log_ok "Executive shortcuts created in ~/.local/bin/"
}

configure_environment() {
  header "CONFIGURING EXECUTIVE ENVIRONMENT"

  # Set git configuration for executive mode
  git config --global user.executive.mode true
  git config --global user.executive.daily_reports true
  git config --global user.executive.architecture_blocking true

  # Add executive profile to shell
  SHELL_RC="$HOME/.$(basename "$SHELL")rc"
  if [[ -f "$SHELL_RC" ]]; then
    if ! grep -q "executive_profile" "$SHELL_RC"; then
      echo "" >> "$SHELL_RC"
      echo "# Executive Mode" >> "$SHELL_RC"
      echo "source ~/.executive_profile" >> "$SHELL_RC"
      log_ok "Executive profile added to $SHELL_RC"
    fi
  fi

  # Create desktop notification for daily accountability
  if command -v osascript &>/dev/null; then  # macOS
    cat > "$HOME/Library/LaunchAgents/executive.daily.plist" << 'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>Label</key>
    <string>executive.daily</string>
    <key>ProgramArguments</key>
    <array>
        <string>/usr/bin/osascript</string>
        <string>-e</string>
        <string>display notification "Daily executive report required" with title "EXECUTIVE ACCOUNTABILITY"</string>
    </array>
    <key>StartCalendarInterval</key>
    <dict>
        <key>Hour</key>
        <integer>9</integer>
        <key>Minute</key>
        <integer>0</integer>
    </dict>
</dict>
</plist>
PLIST
    launchctl load "$HOME/Library/LaunchAgents/executive.daily.plist" 2>/dev/null || true
    log_ok "Daily notification configured (macOS)"
  fi

  log_ok "Executive environment configured"
}

create_first_session_justification() {
  header "INITIAL SESSION JUSTIFICATION"

  echo -e "${C_YELLOW}This is your first executive session. You must justify it:${C_RESET}"
  echo ""

  echo -e "${C_YELLOW}What business outcome will this session generate?${C_RESET}"
  read -p "> " business_outcome

  echo -e "${C_YELLOW}By what deadline?${C_RESET}"
  read -p "> " deadline

  echo -e "${C_YELLOW}What's the revenue impact? (none/low/medium/high)${C_RESET}"
  read -p "> " revenue_impact

  # Save first justification
  cat > "$HOME/.claude_session_justification" << EOF
SESSION_START: $(date)
BUSINESS_OUTCOME: $business_outcome
DEADLINE: $deadline
REVENUE_IMPACT: $revenue_impact
TYPE: executive_mode_activation
STATUS: active
EOF

  echo ""
  echo -e "${C_GREEN}✓ Session justified: $business_outcome${C_RESET}"
  echo -e "${C_GREEN}✓ Deadline: $deadline${C_RESET}"
  echo -e "${C_GREEN}✓ Revenue impact: $revenue_impact${C_RESET}"
}

show_executive_dashboard() {
  header "EXECUTIVE MODE ACTIVATED"

  echo -e "${C_GREEN}🚀 EXECUTIVE TRANSFORMATION COMPLETE${C_RESET}"
  echo ""

  echo -e "${C_BOLD}Available Commands:${C_RESET}"
  echo -e "  ${C_CYAN}decide${C_RESET} \"decision topic\"    - Make rapid executive decisions"
  echo -e "  ${C_CYAN}validate${C_RESET} \"task\"            - Validate revenue potential"
  echo -e "  ${C_CYAN}report${C_RESET}                      - Complete daily accountability"
  echo -e "  ${C_CYAN}summary${C_RESET}                     - View weekly performance"
  echo -e "  ${C_CYAN}justify${C_RESET}                     - Justify current session"
  echo ""

  echo -e "${C_BOLD}Daily Discipline:${C_RESET}"
  echo -e "  • Daily report at 9:00 AM (automated reminder)"
  echo -e "  • Git commits blocked without daily report"
  echo -e "  • Architecture terms blocked in commit messages"
  echo -e "  • Non-revenue work automatically blocked"
  echo -e "  • Session justification required"
  echo ""

  echo -e "${C_BOLD}Success Metrics:${C_RESET}"
  echo -e "  • Revenue-generating work ratio > 80%"
  echo -e "  • Decision time average < 60 seconds"
  echo -e "  • Daily accountability compliance 7/7"
  echo -e "  • Zero architecture addiction violations"
  echo ""

  echo -e "${C_RED}REMEMBER: NO MERCY. NO DOUBTS. NO BYPASS.${C_RESET}"
  echo ""

  # Show immediate next actions
  echo -e "${C_BOLD}IMMEDIATE ACTIONS:${C_RESET}"
  echo -e "1. Complete your first daily report: ${C_CYAN}report${C_RESET}"
  echo -e "2. Make your first executive decision: ${C_CYAN}decide \"What to work on first\"${C_RESET}"
  echo -e "3. Validate your first task: ${C_CYAN}validate \"Task description\"${C_RESET}"
}

# ─────────────────────────────────────────────────────────────────────────────
# MAIN ACTIVATION SEQUENCE
# ─────────────────────────────────────────────────────────────────────────────

main() {
  # Check if already in executive mode
  if [[ -f "$HOME/.executive_profile" ]]; then
    log_warn "Executive mode already activated"
    echo "Use executive commands: decide, validate, report, summary"
    exit 0
  fi

  show_executive_warning
  install_all_systems
  configure_environment
  create_first_session_justification
  show_executive_dashboard

  # Final activation marker
  echo "EXECUTIVE_MODE_ACTIVATED=$(date -Iseconds)" > "$HOME/.executive_mode_active"

  echo ""
  echo -e "${C_BOLD}Executive mode is now ACTIVE.${C_RESET}"
  echo -e "${C_YELLOW}Restart your terminal or run: source ~/.executive_profile${C_RESET}"
}

main "$@"