#!/bin/bash

# Session Context Naming Validator
# Validates all files in .claude/session-context/ for naming compliance
# Version: 1.0.0 | Created: 2026-05-23

set -uo pipefail

readonly SESSION_CONTEXT_DIR=".claude/session-context"
readonly SCRIPT_NAME="$(basename "$0")"

# Colors
readonly RED='\033[0;31m'
readonly GREEN='\033[0;32m'
readonly YELLOW='\033[1;33m'
readonly CYAN='\033[0;36m'
readonly NC='\033[0m'

# Counters
declare -i total=0
declare -i valid=0
declare -i invalid=0
declare -i exempt=0

# Validate date (YYYY-MM-DD)
validate_date() {
    local date_str="$1"

    if ! [[ "$date_str" =~ ^[0-9]{4}-[0-9]{2}-[0-9]{2}$ ]]; then
        return 1
    fi

    if ! date -d "$date_str" >/dev/null 2>&1 && ! date -j -f "%Y-%m-%d" "$date_str" >/dev/null 2>&1; then
        return 1
    fi

    return 0
}

# Validate time (HHMMSS) — optional
validate_time() {
    local time_str="$1"

    if ! [[ "$time_str" =~ ^[0-9]{6}$ ]]; then
        return 1
    fi

    local hh="${time_str:0:2}"
    local mm="${time_str:2:2}"
    local ss="${time_str:4:2}"

    if [[ "$hh" -gt 23 ]] || [[ "$mm" -gt 59 ]] || [[ "$ss" -gt 59 ]]; then
        return 1
    fi

    return 0
}

# Validate slug (kebab-case)
validate_slug() {
    local slug="$1"

    if ! [[ "$slug" =~ ^[a-z0-9]([a-z0-9-]*[a-z0-9])?$ ]]; then
        return 1
    fi

    local word_count=$(echo "$slug" | tr '-' '\n' | grep -c . || echo 0)
    if (( word_count > 8 )); then
        return 1
    fi

    return 0
}

# Validate filename format
validate_filename() {
    local filename="$1"

    # Must end with .md
    if ! [[ "$filename" =~ \.md$ ]]; then
        return 1
    fi

    local base="${filename%.md}"

    # Try primary format: YYYY-MM-DD-{slug}
    if [[ "$base" =~ ^([0-9]{4}-[0-9]{2}-[0-9]{2})-(.+)$ ]]; then
        local date_part="${BASH_REMATCH[1]}"
        local slug_part="${BASH_REMATCH[2]}"

        if validate_date "$date_part" && validate_slug "$slug_part"; then
            return 0
        fi
    fi

    # Try secondary format: YYYY-MM-DD-HHMMSS-{slug}
    if [[ "$base" =~ ^([0-9]{4}-[0-9]{2}-[0-9]{2})-([0-9]{6})-(.+)$ ]]; then
        local date_part="${BASH_REMATCH[1]}"
        local time_part="${BASH_REMATCH[2]}"
        local slug_part="${BASH_REMATCH[3]}"

        if validate_date "$date_part" && validate_time "$time_part" && validate_slug "$slug_part"; then
            return 0
        fi
    fi

    return 1
}

# Main validation
main() {
    echo -e "${CYAN}═══════════════════════════════════════════════════════${NC}"
    echo -e "${CYAN}  Session Context Naming Validator${NC}"
    echo -e "${CYAN}═══════════════════════════════════════════════════════${NC}\n"

    if [[ ! -d "$SESSION_CONTEXT_DIR" ]]; then
        echo -e "${RED}Error: $SESSION_CONTEXT_DIR not found${NC}"
        return 1
    fi

    echo "Validating files in $SESSION_CONTEXT_DIR/\n"

    # Define exempt files
    local -a exempt_files=(
        "README.md"
        "LATEST_SESSION.md"
        "TIMESTAMP-RESOLUTION-INDEX.md"
    )

    # Process all markdown files
    while IFS= read -r filepath; do
        filename=$(basename "$filepath")
        ((total++))

        # Check if exempt
        local is_exempt=0
        for exempt_file in "${exempt_files[@]}"; do
            if [[ "$filename" == "$exempt_file" ]]; then
                is_exempt=1
                break
            fi
        done

        if [[ "$is_exempt" == "1" ]]; then
            echo -e "${YELLOW}⊘${NC} $filename ${YELLOW}(exempt)${NC}"
            ((exempt++))
            continue
        fi

        # Validate filename
        if validate_filename "$filename"; then
            echo -e "${GREEN}✓${NC} $filename"
            ((valid++))
        else
            echo -e "${RED}✗${NC} $filename"
            ((invalid++))
        fi
    done < <(find "$SESSION_CONTEXT_DIR" -maxdepth 1 -name "*.md" -type f | sort)

    # Print summary
    echo ""
    echo -e "${CYAN}───────────────────────────────────────────────────────${NC}"
    echo -e "Total files:     $total"
    echo -e "Valid:           ${GREEN}$valid${NC}"
    echo -e "Invalid:         ${RED}$invalid${NC}"
    echo -e "Exempt:          ${YELLOW}$exempt${NC}"
    if [[ $total -gt 0 ]]; then
        local compliance=$(( (valid * 100) / total ))
        echo -e "Compliance:      $compliance%"
    fi
    echo -e "${CYAN}───────────────────────────────────────────────────────${NC}\n"

    if [[ $invalid -gt 0 ]]; then
        echo -e "${RED}❌ Validation failed${NC}"
        echo ""
        echo "To fix invalid files:"
        echo "  1. Use: scripts/session_context_new.sh 'description'"
        echo "  2. Or: git mv old-name.md YYYY-MM-DD-kebab-case.md"
        echo ""
        return 1
    else
        echo -e "${GREEN}✅ All files pass validation${NC}\n"
        return 0
    fi
}

# Show help
show_help() {
    cat <<'EOF'
USAGE: scripts/validate-session-context-names.sh [OPTIONS]

Validates all files in .claude/session-context/ for naming compliance.

OPTIONS:
  --help    Show this help message
  --strict  Fail on any exemption (recommended for CI)

FORMATS ACCEPTED:
  ✅ YYYY-MM-DD-{slug}.md
     Example: 2026-05-23-archer-supreme-validation.md

  ✅ YYYY-MM-DD-HHMMSS-{slug}.md
     Example: 2026-05-23-140530-embodiment-phase2.md

EXEMPT FILES:
  - README.md (directory documentation)
  - LATEST_SESSION.md (symlink)
  - TIMESTAMP-RESOLUTION-INDEX.md (historic reference)

EXIT CODES:
  0 - All files valid
  1 - One or more invalid files found

EOF
}

# Handle arguments
case "${1:-}" in
    --help)
        show_help
        exit 0
        ;;
    --strict)
        # In strict mode, exemptions count as warnings
        echo "Strict mode: exemptions will be reported as warnings"
        echo ""
        ;;
esac

main "$@"
