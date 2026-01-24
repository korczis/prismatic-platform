#!/bin/bash

# Verify Commit Scope Script
# Ensures commit messages have appropriate scope and files match the scope
# Usage: ./verify_commit_scope.sh [options]

set -euo pipefail

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# Configuration
VALID_SCOPES=("perimeter" "platform" "shared" "aiad" "ci")

# Parse arguments
if [[ "${1:-}" == "--check-scope" ]]; then
    CHECK_MODE="check-scope"
    FILE_PATH="${2:-}"
else
    COMMIT_MSG_FILE="${1:-}"
    CHECK_MODE="validate"
fi

# Helper functions
print_error() {
    echo -e "${RED}ERROR: $1${NC}" >&2
}

print_success() {
    echo -e "${GREEN}✓ $1${NC}"
}

print_warning() {
    echo -e "${YELLOW}⚠ $1${NC}"
}

print_info() {
    echo -e "${BLUE}ℹ $1${NC}"
}

# Check if running in check-scope mode
if [[ "$CHECK_MODE" == "check-scope" ]]; then
    if [[ -z "$FILE_PATH" ]]; then
        print_error "Usage: $0 --check-scope <file_path>"
        exit 1
    fi

    # Determine required scope based on file path
    determine_scope() {
        local path="$1"

        if [[ "$path" =~ ^lib/sparkline/perimeter/ ]] || \
           [[ "$path" =~ ^lib/sparkline_web/.*perimeter ]] || \
           [[ "$path" =~ ^test/.*perimeter ]] || \
           [[ "$path" =~ ^docs/perimeter/ ]]; then
            echo "perimeter"
        elif [[ "$path" =~ ^\.aiad/ ]] || \
             [[ "$path" =~ ^\.claude/ ]] || \
             [[ "$path" =~ CLAUDE\.md$ ]]; then
            echo "aiad"
        elif [[ "$path" =~ ^\.gitlab-ci\.yml$ ]] || \
             [[ "$path" =~ ^\.github/ ]] || \
             [[ "$path" =~ ^scripts/ci/ ]]; then
            echo "ci"
        elif [[ "$path" =~ ^config/ ]] || \
             [[ "$path" =~ ^lib/sparkline/core/shared/ ]]; then
            echo "shared"
        else
            echo "platform"
        fi
    }

    SCOPE=$(determine_scope "$FILE_PATH")
    echo "Scope required: $SCOPE"
    exit 0
fi

# Function to extract scope from commit message
extract_scope() {
    local msg="$1"
    local scope=""

    # Check for scope pattern: "scope: message"
    if [[ "$msg" =~ ^([a-z]+): ]]; then
        scope="${BASH_REMATCH[1]}"
    fi

    echo "$scope"
}

# Function to validate scope
validate_scope() {
    local scope="$1"

    for valid_scope in "${VALID_SCOPES[@]}"; do
        if [[ "$scope" == "$valid_scope" ]]; then
            return 0
        fi
    done

    return 1
}

# Function to get modified files
get_modified_files() {
    git diff --cached --name-only
}

# Function to check if file belongs to scope
file_matches_scope() {
    local file="$1"
    local scope="$2"

    case "$scope" in
        perimeter)
            if [[ "$file" =~ ^lib/sparkline/perimeter/ ]] || \
               [[ "$file" =~ ^lib/sparkline_web/.*perimeter ]] || \
               [[ "$file" =~ ^test/.*perimeter ]] || \
               [[ "$file" =~ ^docs/perimeter/ ]] || \
               [[ "$file" =~ ^priv/repo/migrations/.*perimeter ]]; then
                return 0
            fi
            ;;
        platform)
            if [[ "$file" =~ ^lib/sparkline/ ]] && \
               ! [[ "$file" =~ perimeter ]] || \
               [[ "$file" =~ ^lib/sparkline_web/ ]] && \
               ! [[ "$file" =~ perimeter ]]; then
                return 0
            fi
            ;;
        shared)
            if [[ "$file" =~ ^config/ ]] || \
               [[ "$file" =~ ^lib/sparkline/core/shared/ ]] || \
               [[ "$file" =~ ^mix\.exs$ ]] || \
               [[ "$file" =~ ^mix\.lock$ ]]; then
                return 0
            fi
            ;;
        aiad)
            if [[ "$file" =~ ^\.aiad/ ]] || \
               [[ "$file" =~ ^\.claude/ ]] || \
               [[ "$file" =~ CLAUDE\.md$ ]]; then
                return 0
            fi
            ;;
        ci)
            if [[ "$file" =~ ^\.gitlab-ci\.yml$ ]] || \
               [[ "$file" =~ ^\.github/ ]] || \
               [[ "$file" =~ ^scripts/ ]] || \
               [[ "$file" =~ ^Dockerfile ]] || \
               [[ "$file" =~ ^fly.*\.toml$ ]]; then
                return 0
            fi
            ;;
    esac

    return 1
}

# Main validation logic
main() {
    # Read commit message
    if [[ -z "$COMMIT_MSG_FILE" ]]; then
        print_error "No commit message file provided"
        print_info "Usage: $0 <commit_msg_file>"
        exit 1
    fi

    if [[ ! -f "$COMMIT_MSG_FILE" ]]; then
        print_error "Commit message file not found: $COMMIT_MSG_FILE"
        exit 1
    fi

    COMMIT_MSG=$(cat "$COMMIT_MSG_FILE")
    FIRST_LINE=$(echo "$COMMIT_MSG" | head -n 1)

    # Skip validation for merge commits
    if [[ "$FIRST_LINE" =~ ^Merge ]]; then
        print_info "Merge commit detected, skipping scope validation"
        exit 0
    fi

    # Skip validation for revert commits
    if [[ "$FIRST_LINE" =~ ^Revert ]]; then
        print_info "Revert commit detected, skipping scope validation"
        exit 0
    fi

    # Extract scope
    SCOPE=$(extract_scope "$FIRST_LINE")

    if [[ -z "$SCOPE" ]]; then
        print_error "Commit message missing scope prefix"
        print_info "Format: <scope>: <message>"
        print_info "Valid scopes: ${VALID_SCOPES[*]}"
        echo ""
        echo "Examples:"
        echo "  perimeter: Add risk scoring algorithm"
        echo "  platform: Update authentication logic"
        echo "  shared: Configure database connections"
        echo "  aiad: Update agent registry"
        echo "  ci: Fix GitLab pipeline"
        exit 1
    fi

    # Validate scope
    if ! validate_scope "$SCOPE"; then
        print_error "Invalid scope: $SCOPE"
        print_info "Valid scopes: ${VALID_SCOPES[*]}"
        exit 1
    fi

    print_success "Valid scope detected: $SCOPE"

    # Get modified files
    MODIFIED_FILES=$(get_modified_files)

    if [[ -z "$MODIFIED_FILES" ]]; then
        print_warning "No staged files found"
        exit 0
    fi

    # Check each file matches scope
    VIOLATIONS=()
    CHECKED_COUNT=0

    while IFS= read -r file; do
        ((CHECKED_COUNT++))
        if ! file_matches_scope "$file" "$SCOPE"; then
            VIOLATIONS+=("$file")
        fi
    done <<< "$MODIFIED_FILES"

    # Report results
    if [[ ${#VIOLATIONS[@]} -eq 0 ]]; then
        print_success "All $CHECKED_COUNT files match scope '$SCOPE'"
    else
        print_error "Scope violation detected!"
        echo ""
        echo "Commit scope: $SCOPE"
        echo "Files outside scope:"
        for file in "${VIOLATIONS[@]}"; do
            echo "  - $file"
        done
        echo ""

        # Suggest correct scope
        print_info "Suggestions:"
        echo "1. Use 'shared:' scope for cross-boundary changes (requires justification)"
        echo "2. Split changes into separate commits with appropriate scopes"
        echo "3. For emergency fixes, use --no-verify (will be logged)"

        exit 1
    fi

    # Check for shared scope justification
    if [[ "$SCOPE" == "shared" ]]; then
        if ! grep -q "JUSTIFICATION:" "$COMMIT_MSG_FILE"; then
            print_warning "Shared scope requires justification"
            print_info "Add 'JUSTIFICATION: <reason>' to commit message"
        else
            print_success "Shared scope justification found"
        fi
    fi
}

# Run main function
main