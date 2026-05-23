#!/bin/bash

# Fix Session Context File Names
# Renames non-compliant files in .claude/session-context/
# Version: 1.0.0 | Created: 2026-05-23

set -uo pipefail

readonly SESSION_CONTEXT_DIR=".claude/session-context"

# Colors
readonly RED='\033[0;31m'
readonly GREEN='\033[0;32m'
readonly YELLOW='\033[1;33m'
readonly CYAN='\033[0;36m'
readonly NC='\033[0m'

# Generate slug from filename
slugify() {
    local name="$1"
    name="${name%.md}"  # Remove extension
    name=$(echo "$name" | tr '[:upper:]' '[:lower:]')  # Lowercase
    name=$(echo "$name" | tr '_' '-')  # Underscores to hyphens
    name=$(echo "$name" | sed 's/[^a-z0-9-]//g')  # Remove special chars
    name=$(echo "$name" | sed 's/--*/-/g')  # Multiple hyphens to single
    name=$(echo "$name" | sed 's/^-\|-$//g')  # Trim hyphens
    echo "$name"
}

# Suggest new filename
suggest_new_name() {
    local old_name="$1"
    local today=$(date -u +"%Y-%m-%d")
    local slug=$(slugify "$old_name")

    if [[ -n "$slug" ]]; then
        echo "${today}-${slug}.md"
    else
        echo "${today}-file.md"
    fi
}

# Check if file should be fixed
should_fix() {
    local filename="$1"

    # Skip markdown files that are already compliant
    if [[ "$filename" =~ ^[0-9]{4}-[0-9]{2}-[0-9]{2}.*\.md$ ]]; then
        return 1  # Already compliant
    fi

    # Skip exempt files
    case "$filename" in
        README.md|LATEST_SESSION.md|TIMESTAMP-RESOLUTION-INDEX.md)
            return 1
            ;;
    esac

    return 0
}

main() {
    echo -e "${CYAN}═══════════════════════════════════════════════════════${NC}"
    echo -e "${CYAN}  Session Context File Name Fixer${NC}"
    echo -e "${CYAN}═══════════════════════════════════════════════════════${NC}\n"

    cd "$SESSION_CONTEXT_DIR" || exit 1

    local to_fix=()
    local fixed=0
    local skipped=0

    # Find files to fix
    for filename in *.md; do
        [[ ! -f "$filename" ]] && continue

        if should_fix "$filename"; then
            to_fix+=("$filename")
        fi
    done

    if [[ ${#to_fix[@]} -eq 0 ]]; then
        echo -e "${GREEN}✅ No files need fixing${NC}\n"
        return 0
    fi

    # Dry run: show what would be fixed
    echo "Files to fix (${#to_fix[@]}):\n"
    for old_name in "${to_fix[@]}"; do
        new_name=$(suggest_new_name "$old_name")
        echo -e "${YELLOW}→${NC} $old_name"
        echo -e "  ${GREEN}$new_name${NC}\n"
    done

    # Ask for confirmation
    echo -e "${CYAN}Proceed with renaming?${NC} (yes/no)"
    read -r response

    if [[ "$response" != "yes" ]]; then
        echo "Cancelled."
        return 0
    fi

    # Execute fixes
    echo ""
    echo "Renaming files..."
    echo ""

    for old_name in "${to_fix[@]}"; do
        new_name=$(suggest_new_name "$old_name")

        if [[ -f "$new_name" ]]; then
            echo -e "${RED}✗${NC} $old_name (skipped: $new_name already exists)"
            ((skipped++))
            continue
        fi

        if git mv "$old_name" "$new_name" 2>/dev/null; then
            echo -e "${GREEN}✓${NC} $old_name → $new_name"
            ((fixed++))
        else
            echo -e "${RED}✗${NC} $old_name (git mv failed)"
            ((skipped++))
        fi
    done

    echo ""
    echo -e "${CYAN}───────────────────────────────────────────────────────${NC}"
    echo "Fixed: ${GREEN}$fixed${NC}"
    echo "Skipped: ${RED}$skipped${NC}"
    echo -e "${CYAN}───────────────────────────────────────────────────────${NC}\n"

    if [[ $fixed -gt 0 ]]; then
        echo -e "Next step: ${CYAN}/commit${NC}"
    fi
}

main "$@"
