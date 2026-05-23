#!/bin/bash

# Session Context File Generator
# Creates properly-formatted session context files with standard headers
# Version: 2.0.0 | Created: 2026-05-23 | Updated: 2026-05-23
#
# Supports two formats:
#   - Primary (default): YYYY-MM-DD-{slug}.md
#   - Secondary: YYYY-MM-DD-HHMMSS-{slug}.md (with --with-time)

set -euo pipefail

# Configuration
readonly SESSION_CONTEXT_DIR=".claude/session-context"
readonly SCRIPT_NAME="$(basename "$0")"

# Colors for output
readonly RED='\033[0;31m'
readonly GREEN='\033[0;32m'
readonly BLUE='\033[0;34m'
readonly YELLOW='\033[1;33m'
readonly NC='\033[0m' # No Color

# Print colored output
print_info() {
    echo -e "${BLUE}ℹ${NC} $*"
}

print_success() {
    echo -e "${GREEN}✓${NC} $*"
}

print_warning() {
    echo -e "${YELLOW}⚠${NC} $*"
}

print_error() {
    echo -e "${RED}✗${NC} $*" >&2
}

# Show usage
show_usage() {
    cat <<'EOF'
USAGE: scripts/session_context_new.sh [OPTIONS] <mission-description>

Create a new session context file with proper timestamped naming.

ARGUMENTS:
  mission-description     Human-readable mission description (required)
                         Example: "archer supreme validation"

OPTIONS:
  --date <YYYY-MM-DD>    Custom date (default: today)
  --with-time            Include HHMMSS in filename (secondary format)
  --template <name>      Template type: full (default), minimal, quick
  --dry-run              Preview filename without creating
  --help                 Show this help message

FORMATS:
  Primary (default):      YYYY-MM-DD-{slug}.md
                         Example: 2026-05-23-archer-supreme-validation.md

  Secondary (--with-time): YYYY-MM-DD-HHMMSS-{slug}.md
                         Example: 2026-05-23-140530-archer-supreme-validation.md

TEMPLATES:
  full     - Complete sections (Summary, Status, Deliverables, Validation)
  minimal  - Lightweight format (Title, Status, Summary only)
  quick    - Single-line mission note format

EXAMPLES:
  # Standard usage (no time component)
  scripts/session_context_new.sh "archer supreme validation"

  # With time component
  scripts/session_context_new.sh "dashboard phase 1" --with-time

  # Minimal template
  scripts/session_context_new.sh "ma dd cez REDACTED" --template minimal

  # Custom date
  scripts/session_context_new.sh "session" --date 2026-05-14 --dry-run

EOF
}

# Validate date format
validate_date() {
    local date_str="$1"

    # Check format
    if ! [[ "$date_str" =~ ^[0-9]{4}-[0-9]{2}-[0-9]{2}$ ]]; then
        print_error "Invalid date format: '$date_str' (expected YYYY-MM-DD)"
        return 1
    fi

    # Validate with date command
    if ! date -d "$date_str" >/dev/null 2>&1 && ! date -j -f "%Y-%m-%d" "$date_str" >/dev/null 2>&1; then
        print_error "Invalid date: '$date_str' is not a valid date"
        return 1
    fi

    return 0
}

# Sanitize mission description to slug
mission_to_slug() {
    local mission="$1"

    # Convert to lowercase, replace spaces/underscores with hyphens
    local slug=$(echo "$mission" | \
        tr '[:upper:]' '[:lower:]' | \
        tr '_' '-' | \
        sed 's/[^a-z0-9-]//g' | \
        sed 's/--*/-/g' | \
        sed 's/^-\|-$//g')

    # Limit to 8 words (max 8 hyphen-separated segments)
    local word_count=$(echo "$slug" | tr '-' '\n' | grep -c . || echo 0)
    if (( word_count > 8 )); then
        slug=$(echo "$slug" | cut -d'-' -f1-8)
        print_warning "Slug truncated to 8 words: $slug"
    fi

    echo "$slug"
}

# Generate standard full template
template_full() {
    local title="$1"
    local date="$2"

    cat <<'TEMPLATE_EOF'
# [TITLE]

**Mission**: [Mission description]
**Status**: IN PROGRESS
**Date**: [DATE]
**Deliverables**: [List deliverables]

## Summary

[Executive summary of the session]

## Context

[Background and rationale]

## Status

- **Progress**: [0-100%]
- **Blockers**: [Any blockers]
- **Next Steps**: [What's next]

## Validation Results

[Test results, quality checks, doctrine compliance]

## References

[Related sessions, issues, PRs, documentation]

---

**Created**: [DATE]
**Last Updated**: [DATE]
**Session ID**: [Auto-generated or manual ID]
TEMPLATE_EOF
}

# Generate minimal template
template_minimal() {
    local title="$1"
    local date="$2"

    cat <<'TEMPLATE_EOF'
# [TITLE]

**Status**: IN PROGRESS
**Date**: [DATE]

## Summary

[Summary of work]
TEMPLATE_EOF
}

# Generate quick template
template_quick() {
    local title="$1"
    local date="$2"

    cat <<'TEMPLATE_EOF'
# [TITLE]

**Date**: [DATE] | **Status**: IN PROGRESS

[Quick mission note]
TEMPLATE_EOF
}

# Main function
main() {
    # Parse arguments
    local mission=""
    local date=$(date -u +"%Y-%m-%d")
    local time=$(date -u +"%H%M%S")
    local with_time=0
    local template="full"
    local dry_run=0

    while [[ $# -gt 0 ]]; do
        case "$1" in
            --date)
                date="$2"
                shift 2
                ;;
            --with-time)
                with_time=1
                shift
                ;;
            --template)
                template="$2"
                shift 2
                ;;
            --dry-run)
                dry_run=1
                shift
                ;;
            --help)
                show_usage
                return 0
                ;;
            -*)
                print_error "Unknown option: $1"
                show_usage
                return 1
                ;;
            *)
                mission="$1"
                shift
                ;;
        esac
    done

    # Validate inputs
    if [[ -z "$mission" ]]; then
        print_error "Mission description required"
        show_usage
        return 1
    fi

    if ! validate_date "$date"; then
        return 1
    fi

    if ! [[ "$template" =~ ^(full|minimal|quick)$ ]]; then
        print_error "Invalid template: $template (must be full, minimal, or quick)"
        return 1
    fi

    # Generate filename
    local slug=$(mission_to_slug "$mission")
    local filename
    if (( with_time )); then
        filename="${date}-${time}-${slug}.md"
    else
        filename="${date}-${slug}.md"
    fi
    local filepath="${SESSION_CONTEXT_DIR}/${filename}"

    # Check if file exists
    if [[ -f "$filepath" ]]; then
        print_error "File already exists: $filepath"
        return 1
    fi

    # Show what we're about to do
    print_info "Creating session context file..."
    echo "  Date: $date"
    if (( with_time )); then
        echo "  Time: $time (UTC)"
    fi
    echo "  Mission: $mission"
    echo "  Slug: $slug"
    echo "  Format: $(( with_time )) && echo 'YYYY-MM-DD-HHMMSS-{slug}' || echo 'YYYY-MM-DD-{slug}'"
    echo "  Filename: $filename"
    echo "  Template: $template"

    # Dry run - just show filename and exit
    if (( dry_run )); then
        echo ""
        print_success "Preview: $filepath"
        return 0
    fi

    # Create session-context directory if needed
    if [[ ! -d "$SESSION_CONTEXT_DIR" ]]; then
        mkdir -p "$SESSION_CONTEXT_DIR"
        print_info "Created directory: $SESSION_CONTEXT_DIR"
    fi

    # Generate content based on template
    local content=""
    local title=$(echo "$mission" | sed 's/^./\U&/')  # Capitalize first letter

    case "$template" in
        full)
            content=$(template_full "$title" "$date")
            content=$(echo "$content" | sed "s/\[TITLE\]/$title/g" | sed "s/\[DATE\]/$date/g")
            ;;
        minimal)
            content=$(template_minimal "$title" "$date")
            content=$(echo "$content" | sed "s/\[TITLE\]/$title/g" | sed "s/\[DATE\]/$date/g")
            ;;
        quick)
            content=$(template_quick "$title" "$date")
            content=$(echo "$content" | sed "s/\[TITLE\]/$title/g" | sed "s/\[DATE\]/$date/g")
            ;;
    esac

    # Write file
    echo "$content" > "$filepath"

    print_success "Created: $filepath"

    # Add to git
    if git add "$filepath" 2>/dev/null; then
        print_success "Added to git staging area"
    else
        print_warning "Could not add to git (run 'git add $filepath' manually)"
    fi

    echo ""
    print_info "Next steps:"
    echo "  1. Edit: $filepath"
    echo "  2. Commit: /commit"

    return 0
}

# Run main function
main "$@"
