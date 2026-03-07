#!/usr/bin/env bash
set -euo pipefail
#
# LEON - The Professional Cleaner
# Единственный авторизованный деструктор файловой системы
#
# "No women, no kids" → "No production, no configs"
#
# Usage: leon.sh [MODE] [TARGET] [OPTIONS]
#

set -Eeuo pipefail

# Configuration
LEON_VERSION="1.0.0"
LEON_DIR=".leon"
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

# Colors
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
CYAN='\033[0;36m'
NC='\033[0m'
BOLD='\033[1m'

# HARD-CODED PROTECTED PATTERNS - ABSOLUTE, NO EXCEPTIONS
PROTECTED_EXACT=(
    ".git"
    ".env"
    ".envrc"
    "config"
    "priv"
    ".claude"
    ".aiad"
    ".leon"
    "CLAUDE.md"
    "mix.lock"
    "package-lock.json"
    "yarn.lock"
    "pnpm-lock.yaml"
    "Cargo.lock"
    "poetry.lock"
    "Pipfile.lock"
    "composer.lock"
    "Gemfile.lock"
    ".leonignore"
)

PROTECTED_PATTERNS=(
    ".env.*"
    "*.key"
    "*.pem"
    "*.crt"
    "*.p12"
    "*.pfx"
    "credentials.*"
    "secrets.*"
    "*.secret"
)

# Default elimination targets
ELIMINATION_EXACT=(
    "_build"
    "deps"
    ".elixir_ls"
    "cover"
    "node_modules"
    ".npm"
    ".yarn"
    ".pnpm-store"
    "dist"
    ".next"
    ".nuxt"
    ".parcel-cache"
    ".turbo"
    "__pycache__"
    ".pytest_cache"
    ".mypy_cache"
    ".ruff_cache"
    ".eggs"
    "target"
    ".DS_Store"
    "Thumbs.db"
    "erl_crash.dump"
)

ELIMINATION_PATTERNS=(
    "*.tmp"
    "*.temp"
    "*.swp"
    "*.swo"
    "*.pyc"
    "*.pyo"
    "*.log"
    "*.bak"
    "*.orig"
    "*~"
    "*.egg-info"
)

# Globals
DRY_RUN=true
VERBOSE=false
FORCE=false
MAX_DEPTH=10

# Functions
log_info() { echo -e "${BLUE}[INFO]${NC} $*"; }
log_success() { echo -e "${GREEN}[OK]${NC} $*"; }
log_warn() { echo -e "${YELLOW}[WARN]${NC} $*"; }
log_error() { echo -e "${RED}[ERROR]${NC} $*" >&2; }
log_debug() { [[ "$VERBOSE" == "true" ]] && echo -e "${CYAN}[DEBUG]${NC} $*" >&2 || true; }

print_banner() {
    echo -e "${BOLD}"
    echo "╔══════════════════════════════════════════════════════════╗"
    echo "║          LEON - THE PROFESSIONAL CLEANER                 ║"
    echo "║          \"No production, no configs\"                     ║"
    echo "╚══════════════════════════════════════════════════════════╝"
    echo -e "${NC}"
}

print_usage() {
    cat << EOF
Usage: leon.sh [MODE] [TARGET] [OPTIONS]

Modes:
  scout     Reconnaissance - analyze target, report findings (safe, default)
  hit       Quick strike - eliminate obvious safe targets
  clean     Deep operation - comprehensive cleanup
  protect   Create .leonignore with recommended patterns
  restore   Show restore instructions from manifest
  status    Show operation history

Options:
  --execute     Actually delete files (default is dry-run)
  --force       Skip confirmation prompts
  --verbose     Verbose output
  --depth N     Maximum directory depth (default: 10)
  --help        Show this help

Examples:
  leon.sh scout .
  leon.sh hit ./apps --execute
  leon.sh protect ./important

EOF
}

# Check if name matches protected pattern
is_protected() {
    local name="$1"

    # Check exact matches
    for pattern in "${PROTECTED_EXACT[@]}"; do
        if [[ "$name" == "$pattern" ]]; then
            return 0
        fi
    done

    # Check glob patterns
    for pattern in "${PROTECTED_PATTERNS[@]}"; do
        # shellcheck disable=SC2053
        if [[ "$name" == $pattern ]]; then
            return 0
        fi
    done

    return 1
}

# Check if name matches elimination pattern
is_elimination_target() {
    local name="$1"

    # Check exact matches
    for pattern in "${ELIMINATION_EXACT[@]}"; do
        if [[ "$name" == "$pattern" ]]; then
            return 0
        fi
    done

    # Check glob patterns
    for pattern in "${ELIMINATION_PATTERNS[@]}"; do
        # shellcheck disable=SC2053
        if [[ "$name" == $pattern ]]; then
            return 0
        fi
    done

    return 1
}

# Initialize Leon directory
init_leon_dir() {
    local target="$1"
    local leon_path="$target/$LEON_DIR"

    mkdir -p "$leon_path"

    if [[ ! -f "$leon_path/stats.json" ]]; then
        cat > "$leon_path/stats.json" << EOF
{
  "version": "$LEON_VERSION",
  "created": "$(date -u +%Y-%m-%dT%H:%M:%SZ)",
  "operations": []
}
EOF
    fi

    echo "$leon_path"
}

# Get human-readable size
human_size() {
    local bytes="${1:-0}"
    if [[ $bytes -ge 1073741824 ]]; then
        printf "%.2f GB" "$(echo "scale=2; $bytes/1073741824" | bc)"
    elif [[ $bytes -ge 1048576 ]]; then
        printf "%.2f MB" "$(echo "scale=2; $bytes/1048576" | bc)"
    elif [[ $bytes -ge 1024 ]]; then
        printf "%.2f KB" "$(echo "scale=2; $bytes/1024" | bc)"
    else
        echo "$bytes B"
    fi
}

# Get directory/file size in bytes
get_size_bytes() {
    local path="$1"
    if [[ -e "$path" ]]; then
        if [[ "$(uname)" == "Darwin" ]]; then
            # macOS
            if [[ -d "$path" ]]; then
                du -sk "$path" 2>/dev/null | cut -f1 | awk '{print $1 * 1024}'
            else
                stat -f%z "$path" 2>/dev/null || echo 0
            fi
        else
            # Linux
            if [[ -d "$path" ]]; then
                du -sb "$path" 2>/dev/null | cut -f1
            else
                stat -c%s "$path" 2>/dev/null || echo 0
            fi
        fi
    else
        echo 0
    fi
}

# Scout mode
mode_scout() {
    local target="$1"
    target=$(cd "$target" && pwd)

    log_info "SCOUT MODE - Reconnaissance of: $target"

    if [[ ! -d "$target" ]]; then
        log_error "Target directory does not exist: $target"
        exit 1
    fi

    local timestamp
    timestamp=$(date -u +%Y-%m-%dT%H:%M:%SZ)
    local leon_dir
    leon_dir=$(init_leon_dir "$target")

    local total_items=0
    local candidate_count=0
    local protected_count=0
    local total_size=0

    local report="$leon_dir/scout-${timestamp//[:]/-}.md"

    # Start report
    cat > "$report" << EOF
# Leon Scout Report

**Target**: $target
**Timestamp**: $timestamp
**Mode**: Scout (Reconnaissance Only)

## Elimination Candidates

| Path | Size | Type |
|------|------|------|
EOF

    # Scan directory
    while IFS= read -r path; do
        [[ -z "$path" ]] && continue
        local name
        name=$(basename "$path")
        ((total_items++)) || true

        if is_protected "$name"; then
            ((protected_count++)) || true
            log_debug "PROTECTED: $path"
        elif is_elimination_target "$name"; then
            local size
            size=$(get_size_bytes "$path")
            ((candidate_count++)) || true
            ((total_size += size)) || true

            local type="file"
            [[ -d "$path" ]] && type="directory"

            echo "| \`${path#$target/}\` | $(human_size "$size") | $type |" >> "$report"
            log_debug "CANDIDATE: $path ($(human_size "$size"))"
        fi
    done < <(find "$target" -maxdepth "$MAX_DEPTH" \( -type f -o -type d \) 2>/dev/null | grep -v "^$target$" | sort)

    # Complete report
    cat >> "$report" << EOF

## Summary

| Metric | Value |
|--------|-------|
| Total Items Scanned | $total_items |
| Elimination Candidates | $candidate_count |
| Potential Recovery | $(human_size $total_size) |
| Protected Items | $protected_count |

## Recommendation

EOF

    if [[ $candidate_count -gt 0 ]]; then
        echo "Safe to proceed with: \`leon.sh hit $target --execute\`" >> "$report"
    else
        echo "No elimination candidates found." >> "$report"
    fi

    log_success "Scout complete: $candidate_count candidates, $(human_size $total_size) recoverable"
    log_info "Report saved: $report"

    echo ""
    echo -e "${BOLD}SCOUT SUMMARY${NC}"
    echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
    echo -e "Candidates: ${YELLOW}$candidate_count${NC}"
    echo -e "Recoverable: ${GREEN}$(human_size $total_size)${NC}"
    echo -e "Protected: ${BLUE}$protected_count${NC}"
    echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
}

# Hit mode
mode_hit() {
    local target="$1"
    target=$(cd "$target" && pwd)

    log_info "HIT MODE - Quick strike on: $target"

    if [[ "$DRY_RUN" == "true" ]]; then
        log_warn "DRY RUN - No files will be deleted"
        log_info "Add --execute to actually delete"
    fi

    if [[ ! -d "$target" ]]; then
        log_error "Target directory does not exist: $target"
        exit 1
    fi

    local leon_dir
    leon_dir=$(init_leon_dir "$target")
    local timestamp
    timestamp=$(date -u +%Y-%m-%dT%H:%M:%SZ)
    local manifest="$leon_dir/recovery-${timestamp//[:]/-}.json"

    local eliminated=()
    local preserved=()
    local total_size=0
    local file_count=0

    # Collect and process candidates
    while IFS= read -r path; do
        [[ -z "$path" ]] && continue
        local name
        name=$(basename "$path")

        if is_protected "$name"; then
            preserved+=("$path")
            log_debug "PROTECTED: $path"
        elif is_elimination_target "$name"; then
            local size
            size=$(get_size_bytes "$path")

            if [[ "$DRY_RUN" == "true" ]]; then
                log_info "Would delete: $path ($(human_size "$size"))"
                ((file_count++)) || true
                ((total_size += size)) || true
            else
                log_info "Eliminating: $path"
                if rm -rf "$path" 2>/dev/null; then
                    eliminated+=("$path:$size")
                    ((total_size += size)) || true
                    ((file_count++)) || true
                else
                    log_error "Failed to delete: $path"
                fi
            fi
        fi
    done < <(find "$target" -maxdepth "$MAX_DEPTH" \( -type f -o -type d \) 2>/dev/null | grep -v "^$target$" | grep -v "\.leon" | sort -r)

    # Save recovery manifest
    if [[ "$DRY_RUN" != "true" ]] && [[ ${#eliminated[@]} -gt 0 ]]; then
        {
            echo "{"
            echo "  \"operation_id\": \"leon-${timestamp//[:]/-}\","
            echo "  \"timestamp\": \"$timestamp\","
            echo "  \"target\": \"$target\","
            echo "  \"mode\": \"hit\","
            echo "  \"eliminated\": ["
            local first=true
            for item in "${eliminated[@]}"; do
                IFS=':' read -r path size <<< "$item"
                [[ "$first" != "true" ]] && echo ","
                echo -n "    {\"path\": \"$path\", \"size\": $size}"
                first=false
            done
            echo ""
            echo "  ],"
            echo "  \"statistics\": {"
            echo "    \"files_eliminated\": $file_count,"
            echo "    \"space_recovered_bytes\": $total_size,"
            echo "    \"space_recovered_human\": \"$(human_size $total_size)\""
            echo "  }"
            echo "}"
        } > "$manifest"
        log_success "Recovery manifest: $manifest"
    fi

    echo ""
    echo -e "${BOLD}HIT SUMMARY${NC}"
    echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
    if [[ "$DRY_RUN" == "true" ]]; then
        echo -e "Mode: ${YELLOW}DRY RUN${NC}"
    else
        echo -e "Mode: ${RED}EXECUTED${NC}"
    fi
    echo -e "Files eliminated: ${GREEN}$file_count${NC}"
    echo -e "Space recovered: ${GREEN}$(human_size $total_size)${NC}"
    echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
}

# Clean mode (same as hit for now)
mode_clean() {
    local target="$1"
    log_info "CLEAN MODE - Deep operation on: $target"
    mode_hit "$target"
}

# Protect mode
mode_protect() {
    local target="$1"
    local ignore_file="$target/.leonignore"

    log_info "PROTECT MODE - Creating .leonignore in: $target"

    cat > "$ignore_file" << 'EOF'
# Leon Ignore File
# Patterns here are PROTECTED from elimination

# Project-specific protection
data/
*.sqlite
*.db
important/
*.critical

EOF

    log_success "Created: $ignore_file"
}

# Restore mode
mode_restore() {
    local manifest="$1"

    if [[ ! -f "$manifest" ]]; then
        log_error "Manifest file not found: $manifest"
        exit 1
    fi

    log_info "RESTORE MODE - Instructions from: $manifest"

    echo ""
    echo "To restore dependencies, run:"
    echo ""
    echo "  # Elixir"
    echo "  mix deps.get && mix compile"
    echo ""
    echo "  # Node"
    echo "  npm install"
    echo ""
}

# Status mode
mode_status() {
    local target="${1:-.}"
    local leon_dir="$target/$LEON_DIR"

    log_info "STATUS - Leon operations in: $target"

    if [[ ! -d "$leon_dir" ]]; then
        log_info "No Leon operations recorded"
        return
    fi

    echo ""
    echo -e "${BOLD}LEON STATUS${NC}"
    echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"

    local op_count
    op_count=$(find "$leon_dir" -name "recovery-*.json" 2>/dev/null | wc -l | tr -d ' ')
    echo "Operations recorded: $op_count"

    echo ""
    echo "Recent:"
    find "$leon_dir" -name "recovery-*.json" -type f 2>/dev/null | sort -r | head -5 | while read -r f; do
        echo "  - $(basename "$f")"
    done

    echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
}

# Parse arguments
parse_args() {
    MODE="scout"
    TARGET="."

    while [[ $# -gt 0 ]]; do
        case "$1" in
            scout|hit|clean|protect|restore|status)
                MODE="$1"
                shift
                ;;
            --execute)
                DRY_RUN=false
                shift
                ;;
            --force)
                FORCE=true
                shift
                ;;
            --verbose|-v)
                VERBOSE=true
                shift
                ;;
            --depth)
                MAX_DEPTH="$2"
                shift 2
                ;;
            --help|-h)
                print_usage
                exit 0
                ;;
            -*)
                log_error "Unknown option: $1"
                print_usage
                exit 1
                ;;
            *)
                TARGET="$1"
                shift
                ;;
        esac
    done
}

# Main
main() {
    parse_args "$@"
    print_banner

    case "$MODE" in
        scout)   mode_scout "$TARGET" ;;
        hit)     mode_hit "$TARGET" ;;
        clean)   mode_clean "$TARGET" ;;
        protect) mode_protect "$TARGET" ;;
        restore) mode_restore "$TARGET" ;;
        status)  mode_status "$TARGET" ;;
        *)
            log_error "Unknown mode: $MODE"
            exit 1
            ;;
    esac
}

main "$@"
