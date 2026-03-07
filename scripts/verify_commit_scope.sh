#!/usr/bin/env bash
set -euo pipefail
set -Eeuo pipefail

# Commit Scope Verification Script
# Validates commit scope matches changed files and enforces trailer requirements

readonly SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
readonly PROJECT_ROOT="$(cd "${SCRIPT_DIR}/.." && pwd)"

# Scope to path mappings
declare -A SCOPE_PATTERNS
SCOPE_PATTERNS["perimeter"]="^(apps/prismatic_perimeter|apps/sparkline/lib/sparkline/perimeter|test/.*perimeter|docs/.*[Pp]erimeter)"
SCOPE_PATTERNS["platform"]="^(apps/prismatic_[^p]|apps/sparkline/lib/sparkline/(analysis|decision|intelligence)|docs/)"
SCOPE_PATTERNS["shared"]="^(apps/sparkline/lib/sparkline/(auth|billing|core)|config/|priv/)"
SCOPE_PATTERNS["aiad"]="^(.aiad/|apps/prismatic_agents|.claude/|apps/sparkline/lib/sparkline/aiad/)"
SCOPE_PATTERNS["ci"]="^(.gitlab-ci.yml|scripts/ci/)"

# Required trailers for cross-scope commits
readonly CROSS_SCOPE_TRAILERS=("Cross-Scope-Override" "Justification" "Approved-By" "Ticket")
readonly SHARED_SCOPE_TRAILERS=("Shared-Reason")

usage() {
    cat << 'EOF'
Usage: verify_commit_scope.sh [OPTIONS]

Options:
    --commit-msg FILE    Validate commit message and scope
    --check-scope FILE   Show required scope for a file
    --help              Show this help

Examples:
    verify_commit_scope.sh --check-scope apps/sparkline/lib/sparkline/perimeter/new_feature.ex
    verify_commit_scope.sh --commit-msg .git/COMMIT_EDITMSG

Commit Message Format:
    scope: Subject line

    [Body]

    [Required trailers for cross-scope/shared commits]
    Cross-Scope-Override: true
    Justification: Emergency fix for production
    Approved-By: platform-team
    Ticket: INCIDENT-123

Valid Scopes:
    perimeter   - Perimeter product changes
    platform    - Platform infrastructure changes
    shared      - Shared components (requires Shared-Reason trailer)
    aiad        - AIAD tooling updates
    ci          - CI/CD configuration

EOF
}

log_error() {
    echo "ERROR: $*" >&2
}

log_warning() {
    echo "WARNING: $*" >&2
}

log_info() {
    echo "INFO: $*" >&2
}

get_file_scope() {
    local file="$1"
    local normalized_file="${file#./}"

    for scope in "${!SCOPE_PATTERNS[@]}"; do
        if [[ $normalized_file =~ ${SCOPE_PATTERNS[$scope]} ]]; then
            echo "$scope"
            return 0
        fi
    done

    echo "unknown"
}

get_changed_files() {
    # Get files from git diff if in git context
    if git rev-parse --git-dir > /dev/null 2>&1; then
        # Check for staged files first (for pre-commit hooks)
        if git diff --cached --quiet; then
            # No staged files, check working directory changes
            git diff --name-only HEAD 2>/dev/null || echo ""
        else
            # Show staged files
            git diff --cached --name-only 2>/dev/null || echo ""
        fi
    fi
}

parse_commit_message() {
    local commit_file="$1"
    local subject line trailer_section=false

    if [[ ! -f "$commit_file" ]]; then
        log_error "Commit message file not found: $commit_file"
        return 1
    fi

    # Extract subject line (first non-comment line)
    subject=$(grep -v '^#' "$commit_file" | grep -v '^$' | head -1)

    # Extract trailers (lines with 'Key: value' format after blank line)
    local trailers=()
    while IFS= read -r line; do
        if [[ "$line" =~ ^[A-Za-z-]+:[[:space:]]*.+ ]]; then
            trailers+=("$line")
        fi
    done < "$commit_file"

    echo "SUBJECT:$subject"
    printf "TRAILER:%s\n" "${trailers[@]}"
}

validate_commit_scope() {
    local commit_file="$1"
    local errors=()
    local warnings=()

    # Parse commit message
    local parsed
    parsed=$(parse_commit_message "$commit_file") || return 1

    local subject
    local trailers=()

    while IFS= read -r line; do
        if [[ "$line" =~ ^SUBJECT:(.*)$ ]]; then
            subject="${BASH_REMATCH[1]}"
        elif [[ "$line" =~ ^TRAILER:(.*)$ ]]; then
            trailers+=("${BASH_REMATCH[1]}")
        fi
    done <<< "$parsed"

    # Extract scope from subject
    if [[ ! "$subject" =~ ^([a-z]+): ]]; then
        errors+=("Commit message must start with scope prefix (e.g., 'perimeter: Fix bug')")
        return 1
    fi

    local commit_scope="${BASH_REMATCH[1]}"

    # Check if scope is valid
    if [[ ! " ${!SCOPE_PATTERNS[*]} " =~ " $commit_scope " ]]; then
        errors+=("Invalid scope '$commit_scope'. Valid scopes: ${!SCOPE_PATTERNS[*]}")
    fi

    # Get changed files
    local changed_files
    changed_files=$(get_changed_files)

    if [[ -z "$changed_files" ]]; then
        warnings+=("No changed files detected - may be running outside git context")
        echo "RESULT:WARNING"
        printf "WARNING:%s\n" "${warnings[@]}"
        return 0
    fi

    # Check each file against scope
    local file_scopes=()
    local scope_mismatches=()

    while IFS= read -r file; do
        [[ -z "$file" ]] && continue
        local file_scope
        file_scope=$(get_file_scope "$file")
        file_scopes+=("$file_scope")

        if [[ "$file_scope" != "$commit_scope" && "$file_scope" != "unknown" ]]; then
            scope_mismatches+=("$file (expected: $file_scope, got: $commit_scope)")
        fi
    done <<< "$changed_files"

    # If there are scope mismatches, this might be a cross-scope or shared commit
    if [[ ${#scope_mismatches[@]} -gt 0 ]]; then
        local unique_scopes
        unique_scopes=$(printf "%s\n" "${file_scopes[@]}" | sort -u | grep -v unknown || echo "$commit_scope")

        if [[ $(echo "$unique_scopes" | wc -l) -gt 1 ]]; then
            # Cross-scope commit - check for required trailers
            local has_cross_scope_override=false
            local missing_trailers=()

            for required_trailer in "${CROSS_SCOPE_TRAILERS[@]}"; do
                local found=false
                for trailer in "${trailers[@]}"; do
                    if [[ "$trailer" =~ ^$required_trailer: ]]; then
                        found=true
                        if [[ "$required_trailer" == "Cross-Scope-Override" ]]; then
                            has_cross_scope_override=true
                        fi
                        break
                    fi
                done

                if [[ "$found" == false ]]; then
                    missing_trailers+=("$required_trailer")
                fi
            done

            if [[ ${#missing_trailers[@]} -gt 0 ]]; then
                errors+=("Cross-scope commit detected but missing required trailers: ${missing_trailers[*]}")
                errors+=("Affected files: ${scope_mismatches[*]}")
                errors+=("Add trailers to commit message or split into separate commits")
            else
                warnings+=("Cross-scope override authorized with trailers")
                log_info "Cross-scope commit authorized via trailers"
            fi
        fi
    fi

    # Check shared scope requirements
    if [[ "$commit_scope" == "shared" ]]; then
        local has_shared_reason=false
        for trailer in "${trailers[@]}"; do
            if [[ "$trailer" =~ ^Shared-Reason: ]]; then
                has_shared_reason=true
                break
            fi
        done

        if [[ "$has_shared_reason" == false ]]; then
            errors+=("Shared scope commits require 'Shared-Reason:' trailer")
        fi
    fi

    # Output results
    if [[ ${#errors[@]} -gt 0 ]]; then
        echo "RESULT:ERROR"
        printf "ERROR:%s\n" "${errors[@]}"
        return 1
    elif [[ ${#warnings[@]} -gt 0 ]]; then
        echo "RESULT:WARNING"
        printf "WARNING:%s\n" "${warnings[@]}"
        return 0
    else
        echo "RESULT:SUCCESS"
        echo "INFO:Commit scope validation passed"
        return 0
    fi
}

check_file_scope() {
    local file="$1"
    local scope
    scope=$(get_file_scope "$file")

    echo "File: $file"
    echo "Required scope: $scope"

    if [[ "$scope" == "unknown" ]]; then
        echo "WARNING: File doesn't match any known scope pattern"
        return 1
    fi

    return 0
}

main() {
    case "${1:-}" in
        --commit-msg)
            if [[ -z "${2:-}" ]]; then
                log_error "Commit message file required"
                usage
                exit 1
            fi
            validate_commit_scope "$2"
            ;;
        --check-scope)
            if [[ -z "${2:-}" ]]; then
                log_error "File path required"
                usage
                exit 1
            fi
            check_file_scope "$2"
            ;;
        --help|-h)
            usage
            exit 0
            ;;
        *)
            log_error "Unknown option: ${1:-}"
            usage
            exit 1
            ;;
    esac
}

main "$@"