#!/usr/bin/env bash

# DX Flight Deck - Prismatic Platform Developer Velocity Tool
# ARCHER SUPREME Implementation - 2026-05-30
#
# Provides worktree-aware analysis and ready-to-paste Claude Code prompts
# for any development target: routes, apps, files, or feature slugs.

set -euo pipefail

# Color definitions with NO_COLOR support
if [[ "${NO_COLOR:-}" != "1" && -t 2 ]]; then
  RED='\033[0;31m'
  GREEN='\033[0;32m'
  YELLOW='\033[1;33m'
  BLUE='\033[0;34m'
  CYAN='\033[0;36m'
  NC='\033[0m' # No Color
else
  RED='' GREEN='' YELLOW='' BLUE='' CYAN='' NC=''
fi

# Script directory discovery
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"

# Configuration with environment variable defaults
: "${DX_FLIGHT_DEBUG:=0}"
: "${DX_FLIGHT_TIMEOUT:=10}"
: "${DX_FLIGHT_FORMAT:=markdown}"
: "${DX_FLIGHT_SCOPE:=quick}"
: "${DX_WORKTREE_SAFE:=1}"

# Global variables
FLIGHT_DECK_DIR="$PROJECT_ROOT/.dx/flight"
TARGET=""
TARGET_TYPE=""
WORKTREE_STATE=""
ANALYSIS_SCOPE="quick"
PROMPT_ONLY=0
DRY_RUN=0
FORCE_BYPASS=0

# Cleanup trap
cleanup() {
  local exit_code=$?
  if [[ $exit_code -ne 0 && $DX_FLIGHT_DEBUG -eq 1 ]]; then
    echo -e "${RED}[dx-flight] Error occurred, debug info:${NC}" >&2
    echo -e "${RED}  Target: $TARGET${NC}" >&2
    echo -e "${RED}  Type: $TARGET_TYPE${NC}" >&2
    echo -e "${RED}  Working dir: $(pwd)${NC}" >&2
  fi
}
trap cleanup EXIT

# Logging functions
log_info() {
  printf '%s[dx-flight]%s %s\n' "$CYAN" "$NC" "$*" >&2
}

log_warn() {
  printf '%s[dx-flight WARN]%s %s\n' "$YELLOW" "$NC" "$*" >&2
}

log_error() {
  printf '%s[dx-flight ERROR]%s %s\n' "$RED" "$NC" "$*" >&2
}

log_debug() {
  if [[ $DX_FLIGHT_DEBUG -eq 1 ]]; then
    printf '%s[dx-flight DEBUG]%s %s\n' "$BLUE" "$NC" "$*" >&2
  fi
}

# Help function
show_help() {
  cat << 'EOF'
DX Flight Deck - Prismatic Platform Developer Velocity Tool

USAGE:
  dx-flight.sh <target> [options]

TARGETS:
  /route/path         Analyze route (e.g., /hub/dashboard)
  apps/app_name       Analyze umbrella app (e.g., apps/prismatic_web)
  path/to/file.ex     Analyze specific file
  feature-slug        Free-form development briefing

OPTIONS:
  --scope=SCOPE       Analysis scope: quick, standard, full (default: quick)
  --format=FORMAT     Output format: markdown, json (default: markdown)
  --prompt-only       Generate Claude Code prompt only
  --dry-run           Show what would be analyzed without execution
  --worktree-safe     Enforce WOS compliance (default: enabled)
  --force-bypass      Override worktree safety (emergency use only)
  --debug             Enable debug output
  --help              Show this help

EXAMPLES:
  dx-flight.sh /hub/dashboard
  dx-flight.sh apps/prismatic_web --scope=full
  dx-flight.sh lib/my_module.ex --prompt-only
  dx-flight.sh user-auth --scope=full --format=detailed

OUTPUTS:
  .dx/flight/latest.md                    Latest analysis report
  .dx/flight/YYYY-MM-DD-HH-MM-SS-slug.md Timestamped report

For more information, see docs/development/dx-flight-deck.md
EOF
}

# Input validation and classification
classify_target_type() {
  local target="$1"

  log_debug "Classifying target: $target"

  # Route path pattern
  if [[ "$target" =~ ^/[a-zA-Z0-9_/-]+$ ]]; then
    echo "route"
    return 0
  fi

  # App path pattern
  if [[ "$target" =~ ^apps/[a-zA-Z0-9_]+$ ]]; then
    echo "app"
    return 0
  fi

  # File path pattern
  if [[ "$target" =~ \.(ex|exs|eex|heex|js|ts|css|scss)$ ]]; then
    echo "file"
    return 0
  fi

  # Default to feature slug
  echo "feature"
}

# Git and worktree state detection
detect_worktree_state() {
  local state=""
  local is_worktree=0
  local current_branch=""
  local git_status=""
  local ahead_behind=""

  log_debug "Detecting git/worktree state"

  # Check if we're in a git repository
  if ! git rev-parse --git-dir &>/dev/null; then
    log_error "Not in a git repository"
    return 1
  fi

  # Get current branch
  current_branch=$(git rev-parse --abbrev-ref HEAD 2>/dev/null || echo "unknown")

  # Check if we're in a worktree
  local git_common_dir
  git_common_dir=$(git rev-parse --git-common-dir 2>/dev/null || echo "")
  if [[ "$git_common_dir" != "$(git rev-parse --git-dir 2>/dev/null)" ]]; then
    is_worktree=1
    log_debug "Detected worktree environment"
  else
    log_debug "Detected main repository"
  fi

  # Get git status
  if git diff-index --quiet HEAD -- &>/dev/null; then
    git_status="clean"
  else
    git_status="dirty"
  fi

  # Get ahead/behind status
  local upstream
  upstream=$(git rev-parse --abbrev-ref '@{upstream}' 2>/dev/null || echo "")
  if [[ -n "$upstream" ]]; then
    local ahead behind
    read -r ahead behind <<< "$(git rev-list --left-right --count HEAD..."$upstream" 2>/dev/null || echo "0 0")"
    ahead_behind="${ahead:-0} ${behind:-0}"
  else
    ahead_behind="0 0"
  fi

  # Create state object (bash associative array simulation)
  WORKTREE_STATE=$(cat << EOF
{
  "is_worktree": $is_worktree,
  "current_branch": "$current_branch",
  "git_status": "$git_status",
  "ahead_behind": "$ahead_behind",
  "working_dir": "$(pwd)"
}
EOF
)

  log_debug "Worktree state: $WORKTREE_STATE"
  return 0
}

# WOS compliance validation
validate_wos_compliance() {
  local target_type="$1"
  local is_worktree_json

  log_debug "Validating WOS compliance for target type: $target_type"

  # Extract is_worktree from JSON state (simple grep since we control the format)
  is_worktree_json=$(echo "$WORKTREE_STATE" | grep '"is_worktree"' | grep -o 'true\|false')

  # Non-trivial work requires worktree
  if [[ "$target_type" == "feature" || "$target_type" == "app" ]] && [[ "$is_worktree_json" == "false" ]]; then
    if [[ $FORCE_BYPASS -eq 0 && $DX_WORKTREE_SAFE -eq 1 ]]; then
      log_error "WOS Violation: Non-trivial analysis requires dedicated worktree"
      log_error "Use: just wt-new claude dx-flight-deck"
      log_error "Or override with --force-bypass (not recommended)"
      return 1
    else
      log_warn "WOS compliance bypassed - working in main repository"
    fi
  fi

  return 0
}

# Platform health integration
get_platform_health() {
  local health_score="unknown"
  local health_details=""

  log_debug "Gathering platform health metrics"

  # Run mix health.score with timeout
  if command -v mix &>/dev/null; then
    if health_output=$(timeout "${DX_FLIGHT_TIMEOUT}s" mix health.score 2>/dev/null); then
      health_score=$(echo "$health_output" | grep -o '[0-9]\+' | head -1 || echo "unknown")
      health_details="$health_output"
      log_debug "Platform health score: $health_score"
    else
      log_debug "Could not retrieve platform health score"
      health_details="Health check timed out or unavailable"
    fi
  else
    health_details="Mix not available"
  fi

  echo "Health Score: $health_score"
  if [[ -n "$health_details" ]]; then
    echo "Details: $health_details"
  fi
}

# Quality gates integration
get_quality_gates() {
  local quality_status="unknown"

  log_debug "Checking quality gates"

  if command -v mix &>/dev/null; then
    if quality_output=$(timeout "${DX_FLIGHT_TIMEOUT}s" mix quality.gates 2>/dev/null); then
      # Count passing vs failing gates
      local total_gates passing_gates
      total_gates=$(echo "$quality_output" | grep -c "✓\|✗" || echo "0")
      passing_gates=$(echo "$quality_output" | grep -c "✓" || echo "0")
      quality_status="$passing_gates/$total_gates gates passing"
      echo "Quality Gates: $quality_status"
      echo "Details:"
      echo "$quality_output" | head -10
    else
      echo "Quality Gates: Check timed out or unavailable"
    fi
  else
    echo "Quality Gates: Mix not available"
  fi
}

# File discovery for different target types.
# Emits newline-separated file paths to stdout (deduplicated, capped at 20).
# Avoids the array+pipe-subshell pattern (appends would be lost in the subshell).
discover_related_files() {
  local target="$1"
  local target_type="$2"

  log_debug "Discovering related files for $target_type: $target"

  {
    case "$target_type" in
      "route")
        # Router file is the canonical owner for any route
        if [[ -f "apps/prismatic_web/lib/prismatic_web/router.ex" ]]; then
          echo "apps/prismatic_web/lib/prismatic_web/router.ex"
        fi

        # Try to find controller or LiveView per route segment
        local route_segments segment
        IFS='/' read -ra route_segments <<< "$target"
        for segment in "${route_segments[@]}"; do
          if [[ -n "$segment" ]]; then
            find apps/*/lib -name "*${segment}*controller.ex" 2>/dev/null | head -5
            find apps/*/lib -name "*${segment}*live.ex" 2>/dev/null | head -5
          fi
        done
        ;;

      "app")
        # App-level analysis
        [[ -f "$target/mix.exs" ]] && echo "$target/mix.exs"
        [[ -f "$target/README.md" ]] && echo "$target/README.md"
        if [[ -d "$target/lib" ]]; then
          find "$target/lib" -name "*.ex" 2>/dev/null | head -10
        fi
        ;;

      "file")
        # File-level analysis: the file itself plus its test
        echo "$target"
        local test_file
        test_file=$(echo "$target" | sed 's|/lib/|/test/|; s|\.ex$|_test.exs|')
        [[ -f "$test_file" ]] && echo "$test_file"
        ;;

      "feature")
        # Feature discovery - search lib + test by slug
        find apps/*/lib -name "*${target}*" 2>/dev/null | head -10
        find apps/*/test -name "*${target}*" 2>/dev/null | head -5
        ;;
    esac
  } | sort -u | head -20
}

# Test discovery
discover_test_files() {
  local target="$1"
  local target_type="$2"

  log_debug "Discovering test files for: $target"

  case "$target_type" in
    "route"|"app"|"feature")
      find test/ apps/*/test/ -name "*test*.exs" 2>/dev/null | head -10
      ;;
    "file")
      local test_file
      test_file=$(echo "$target" | sed 's|/lib/|/test/|; s|\.ex$|_test.exs|')
      if [[ -f "$test_file" ]]; then
        echo "$test_file"
      fi
      # Also look for related tests
      local basename_no_ext
      basename_no_ext=$(basename "$target" .ex)
      find test/ apps/*/test/ -name "*${basename_no_ext}*test*.exs" 2>/dev/null | head -5
      ;;
  esac
}

# Validation commands generation
generate_validation_commands() {
  local target_type="$1"

  echo "# Quick Validation Commands"
  echo "just quality                          # Fast quality check"
  echo "mix compile --warnings-as-errors      # Compilation validation"
  echo "mix format --check-formatted          # Format validation"

  case "$target_type" in
    "route"|"app")
      echo ""
      echo "# Web/UI Validation"
      echo "just serve                        # Start development server"
      echo "cd e2e-playwright && npm test tests/mobile-responsive.spec.ts  # Mobile responsiveness"
      echo "cd e2e-playwright && npm run test:visual-proof  # Visual regression testing"
      echo "mix phx.routes | grep '$TARGET'   # Route validation"
      ;;
    "file")
      echo ""
      echo "# File-specific Validation"
      echo "mix test test/**/*$(basename "$TARGET" .ex)*  # Related tests"
      echo "mix dialyzer --halt-exit-status   # Type checking"
      ;;
    "feature")
      echo ""
      echo "# Feature Development"
      echo "just test                         # Full test suite"
      echo "just validate-complete-doctrine   # Full doctrine compliance"
      ;;
  esac

  echo ""
  echo "# Platform Health"
  echo "mix health.score                      # Platform health check"
  echo "mix quality.gates                     # Quality gate status"
  echo "mix check.doctrines                   # 23-pillar compliance"
}

# Risk assessment
assess_risks() {
  local target="$1"
  local target_type="$2"
  local git_status_clean

  # Extract git status from worktree state
  git_status_clean=$(echo "$WORKTREE_STATE" | grep '"git_status"' | grep -q 'clean' && echo "true" || echo "false")

  echo "# Risk Assessment"

  if [[ "$git_status_clean" == "false" ]]; then
    echo "⚠️  **HIGH**: Uncommitted changes in working directory"
  fi

  case "$target_type" in
    "route")
      echo "🔶 **MEDIUM**: Route changes may affect authentication/authorization"
      echo "🔶 **MEDIUM**: LiveView changes may require asset recompilation"
      ;;
    "app")
      echo "🔴 **HIGH**: App-level changes may affect other umbrella apps"
      echo "🔶 **MEDIUM**: Dependency changes may require mix deps.get"
      ;;
    "file")
      echo "🟢 **LOW**: File-level changes with isolated scope"
      ;;
    "feature")
      echo "🔶 **MEDIUM**: Feature scope not yet defined"
      echo "🔶 **MEDIUM**: Cross-cutting concerns possible"
      ;;
  esac

  echo ""
  echo "**Mitigation Strategy**: Start with quick validation, use worktree isolation for complex changes"
}

# Claude Code prompt generation
generate_claude_prompt() {
  local target="$1"
  local target_type="$2"
  local related_files_str="$3"

  echo "# Ready-to-Paste Claude Code Prompt"
  echo ""
  echo '```'

  case "$target_type" in
    "route")
      echo "Analyze and enhance the Prismatic Platform route: $target"
      echo ""
      echo "Context:"
      echo "- This is a Phoenix LiveView application with umbrella architecture"
      echo "- Follow 23-pillar Prismatic doctrine (ZERO, SEAL, PERF, HYGIENE, etc.)"
      echo "- Ensure PERF compliance: <250ms page load, <100ms server response"
      echo "- Maintain WOS compliance if making changes"
      echo ""
      echo "Related files to review:"
      while IFS= read -r file; do
        [[ -n "$file" ]] && echo "- $file"
      done <<< "$related_files_str"
      echo ""
      echo "Requirements:"
      echo "- Analyze current implementation and identify improvements"
      echo "- Ensure responsive design compatibility"
      echo "- Validate authentication/authorization requirements"
      echo "- Suggest performance optimizations"
      echo "- Provide specific implementation steps"
      ;;

    "app")
      echo "Analyze and enhance the Prismatic Platform umbrella app: $target"
      echo ""
      echo "Context:"
      echo "- This is part of a large Elixir umbrella application"
      echo "- Follow 23-pillar Prismatic doctrine compliance"
      echo "- Maintain integration with other umbrella apps"
      echo "- Ensure TACH testing requirements are met"
      echo ""
      echo "App structure:"
      while IFS= read -r file; do
        [[ -n "$file" ]] && echo "- $file"
      done <<< "$related_files_str"
      echo ""
      echo "Requirements:"
      echo "- Analyze app architecture and dependencies"
      echo "- Identify integration points with other apps"
      echo "- Suggest performance and maintainability improvements"
      echo "- Ensure comprehensive test coverage"
      ;;

    "file")
      echo "Analyze and enhance this Prismatic Platform file: $target"
      echo ""
      echo "Context:"
      echo "- Follow Prismatic coding standards and conventions"
      echo "- Ensure ZERO doctrine compliance (no bare rescue/raise)"
      echo "- Maintain SEAL security requirements"
      echo "- Add proper @spec typespecs per DOCS doctrine"
      echo ""
      echo "Related files:"
      while IFS= read -r file; do
        [[ -n "$file" ]] && echo "- $file"
      done <<< "$related_files_str"
      echo ""
      echo "Requirements:"
      echo "- Review current implementation for improvements"
      echo "- Add comprehensive tests if missing"
      echo "- Ensure proper error handling and type safety"
      echo "- Optimize for performance and readability"
      ;;

    "feature")
      echo "Implement feature: $target"
      echo ""
      echo "Context:"
      echo "- Prismatic Platform umbrella application"
      echo "- 23-pillar doctrine compliance required"
      echo "- ARCHER SUPREME quality standards"
      echo "- WOS worktree workflow recommended"
      echo ""
      echo "Potentially related files:"
      while IFS= read -r file; do
        [[ -n "$file" ]] && echo "- $file"
      done <<< "$related_files_str"
      echo ""
      echo "Requirements:"
      echo "- Design feature architecture following platform patterns"
      echo "- Implement with full test coverage (TACH doctrine)"
      echo "- Ensure performance compliance (PERF doctrine)"
      echo "- Create comprehensive documentation"
      echo "- Plan implementation in phases with validation checkpoints"
      ;;
  esac

  echo ""
  echo "Validation Commands:"
  generate_validation_commands "$target_type" | sed 's/^/# /'
  echo ""
  echo "Note: Use worktree for non-trivial changes: just wt-new claude $target"
  echo '```'
}

# Report generation
generate_report() {
  local target="$1"
  local target_type="$2"
  local timestamp
  local slug
  local report_content
  local related_files
  local test_files

  timestamp=$(date '+%Y-%m-%d-%H-%M-%S')
  slug=$(echo "$target" | sed 's|/|-|g; s|[^a-zA-Z0-9-]|-|g; s|--*|-|g; s|^-\|-$||g')

  log_info "Generating flight deck report for $target_type: $target"

  # Ensure report directory exists
  mkdir -p "$FLIGHT_DECK_DIR"

  # Gather analysis data
  related_files=$(discover_related_files "$target" "$target_type")
  test_files=$(discover_test_files "$target" "$target_type")

  # Generate report content
  report_content=$(cat << EOF
# DX Flight Deck Report

**Generated**: $(date)
**Target**: \`$target\` ($target_type)
**Analysis Scope**: $ANALYSIS_SCOPE
**Working Directory**: $(pwd)

---

## 🎯 Mission Briefing

**Objective**: Analyze and enhance $target_type target for optimal developer experience

**Target Classification**: $target_type
- **Route**: Phoenix route analysis with LiveView/controller mapping
- **App**: Umbrella app architecture and integration analysis
- **File**: File-level implementation review and optimization
- **Feature**: Free-form feature development guidance

---

## 📊 Scope Analysis

### Target Details
- **Input**: $target
- **Type**: $target_type
- **Analysis Level**: $ANALYSIS_SCOPE

### Related Files
$(if [[ -n "$related_files" ]]; then
  echo "$related_files" | while IFS= read -r file; do
    [[ -n "$file" ]] && echo "- $file"
  done
else
  echo "- No related files discovered"
fi)

### Test Files
$(if [[ -n "$test_files" ]]; then
  echo "$test_files" | while IFS= read -r file; do
    [[ -n "$file" ]] && echo "- $file"
  done
else
  echo "- No test files discovered"
fi)

---

## 🌳 Git & Worktree State

$WORKTREE_STATE

### WOS Compliance
$(validate_wos_compliance "$target_type" 2>&1 || echo "⚠️ WOS compliance issues detected")

---

## 🏥 Platform Health

$(get_platform_health)

### Quality Gates
$(get_quality_gates)

---

## 🧪 Validation Commands

$(generate_validation_commands "$target_type")

---

## ⚠️ Risk Assessment

$(assess_risks "$target" "$target_type")

---

## 🤖 $(generate_claude_prompt "$target" "$target_type" "$related_files")

---

## 📋 Development Workflow

### Recommended Steps
1. **Setup**: Use dedicated worktree for complex changes: \`just wt-new claude $slug\`
2. **Validation**: Run quick checks: \`just quality\`
3. **Implementation**: Follow Claude Code prompt guidance
4. **Testing**: Comprehensive validation per target type
5. **Integration**: Quality gates and doctrine compliance

### Quick Commands
- \`just serve\` - Start development server
- \`just quality\` - Fast quality validation
- \`just test\` - Run relevant test suite
- \`mix health.score\` - Platform health check

---

**Flight Deck v1.0** | Generated by Prismatic Platform | $(date '+%Y-%m-%d %H:%M:%S')
EOF
)

  # Write timestamped report
  local timestamped_file="$FLIGHT_DECK_DIR/$timestamp-$slug.md"
  echo "$report_content" > "$timestamped_file"

  # Write latest report (always current)
  echo "$report_content" > "$FLIGHT_DECK_DIR/latest.md"

  log_info "Reports generated:"
  log_info "  Latest: $FLIGHT_DECK_DIR/latest.md"
  log_info "  Timestamped: $timestamped_file"

  # Output report content if not in dry-run mode
  if [[ $DRY_RUN -eq 0 ]]; then
    if [[ $PROMPT_ONLY -eq 1 ]]; then
      # Only show the Claude Code prompt section
      echo "$report_content" | sed -n '/# Ready-to-Paste Claude Code Prompt/,$p'
    else
      echo "$report_content"
    fi
  fi
}

# Main execution function
main() {
  local target=""

  # Handle help option first
  if [[ "${1:-}" == "--help" || "${1:-}" == "-h" ]]; then
    show_help
    exit 0
  fi

  # Get target
  if [[ $# -eq 0 ]]; then
    log_error "Target is required"
    show_help
    exit 1
  fi

  target="$1"
  shift

  # Parse options
  while [[ $# -gt 0 ]]; do
    case $1 in
      --scope=*)
        ANALYSIS_SCOPE="${1#*=}"
        shift
        ;;
      --format=*)
        DX_FLIGHT_FORMAT="${1#*=}"
        shift
        ;;
      --prompt-only)
        PROMPT_ONLY=1
        shift
        ;;
      --dry-run)
        DRY_RUN=1
        shift
        ;;
      --worktree-safe)
        DX_WORKTREE_SAFE=1
        shift
        ;;
      --force-bypass)
        FORCE_BYPASS=1
        shift
        ;;
      --debug)
        DX_FLIGHT_DEBUG=1
        shift
        ;;
      --help)
        show_help
        exit 0
        ;;
      *)
        log_error "Unknown option: $1"
        show_help
        exit 1
        ;;
    esac
  done

  # Validate target
  if [[ -z "$target" ]]; then
    log_error "Target is required"
    show_help
    exit 1
  fi

  TARGET="$target"
  TARGET_TYPE=$(classify_target_type "$target")

  log_debug "Starting DX Flight Deck analysis"
  log_debug "Target: $TARGET (type: $TARGET_TYPE)"

  # Dry run mode
  if [[ $DRY_RUN -eq 1 ]]; then
    log_info "DRY RUN MODE - Analysis preview:"
    log_info "  Target: $TARGET"
    log_info "  Type: $TARGET_TYPE"
    log_info "  Scope: $ANALYSIS_SCOPE"
    log_info "  Working directory: $(pwd)"
    exit 0
  fi

  # Detect git/worktree state
  if ! detect_worktree_state; then
    log_error "Failed to detect git/worktree state"
    exit 1
  fi

  # Validate WOS compliance
  if ! validate_wos_compliance "$TARGET_TYPE"; then
    log_error "WOS compliance validation failed"
    exit 1
  fi

  # Change to project root for consistent analysis
  cd "$PROJECT_ROOT"

  # Generate comprehensive analysis
  if ! generate_report "$TARGET" "$TARGET_TYPE"; then
    log_error "Failed to generate analysis report"
    exit 1
  fi

  log_info "DX Flight Deck analysis complete"
}

# Script entry point
if [[ "${BASH_SOURCE[0]}" == "${0}" ]]; then
  if [[ $# -eq 0 ]]; then
    log_error "Target argument is required"
    show_help
    exit 1
  fi

  main "$@"
fi