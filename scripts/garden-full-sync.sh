#!/bin/bash
set -euo pipefail
# Garden Full Sync - GitHub Gists + GitHub Repos + GitLab Repos
# Organizes gists hierarchically by language

set -Eeuo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(dirname "$SCRIPT_DIR")"
GARDEN_DIR="$PROJECT_ROOT/garden"

# Tokens
GITHUB_TOKEN="${GITHUB_TOKEN:-}"
if [ -z "$GITHUB_TOKEN" ]; then
    echo "ERROR: GITHUB_TOKEN environment variable required"
    exit 1
fi
GITLAB_TOKEN="${GITLAB_TOKEN:-}"

# Directories
GISTS_DIR="$GARDEN_DIR/gists"
GISTS_BY_LANG_DIR="$GARDEN_DIR/gists-by-language"
GITHUB_DIR="$GARDEN_DIR/github"
GITLAB_DIR="$GARDEN_DIR/gitlab"

# JSON outputs
GISTS_JSON="$GARDEN_DIR/.gists.json"
GITHUB_JSON="$GARDEN_DIR/.github_repos.json"
GITLAB_JSON="$GARDEN_DIR/.gitlab_repos.json"

# Colors
GREEN='\033[0;32m'
BLUE='\033[0;34m'
YELLOW='\033[0;33m'
NC='\033[0m'

log() { echo -e "${BLUE}[GARDEN]${NC} $1"; }
success() { echo -e "${GREEN}[OK]${NC} $1"; }
warn() { echo -e "${YELLOW}[WARN]${NC} $1"; }

# ============================================================
# GISTS - Hierarchical by Language
# ============================================================
sync_gists() {
    log "=== Syncing GitHub Gists ==="
    mkdir -p "$GISTS_DIR" "$GISTS_BY_LANG_DIR"

    # Fetch all gists metadata
    log "Fetching gist metadata..."
    local all_gists="[]"
    local page=1

    while true; do
        local response=$(curl -s -H "Authorization: token $GITHUB_TOKEN" \
            "https://api.github.com/gists?per_page=100&page=$page")

        local count=$(echo "$response" | jq 'length')
        [ "$count" = "0" ] || [ "$count" = "null" ] && break

        all_gists=$(echo "$all_gists" "$response" | jq -s 'add')
        log "  Page $page: $count gists"
        page=$((page + 1))
        sleep 0.2
    done

    local total=$(echo "$all_gists" | jq 'length')
    log "Total gists: $total"

    # Save metadata
    echo "$all_gists" > "$GISTS_JSON"

    # Clone and organize by language
    log "Cloning and organizing gists..."
    echo "$all_gists" | jq -c '.[]' | while read -r gist; do
        local gist_id=$(echo "$gist" | jq -r '.id')
        local desc=$(echo "$gist" | jq -r '.description // "no-description"' | tr '/' '-' | head -c 50)

        # Get primary language from files
        local lang=$(echo "$gist" | jq -r '.files | to_entries[0].value.language // "Other"' | tr ' ' '-')
        [ "$lang" = "null" ] && lang="Other"

        # Create language directory
        local lang_dir="$GISTS_BY_LANG_DIR/$lang"
        mkdir -p "$lang_dir"

        # Clone to flat directory if not exists
        if [ ! -d "$GISTS_DIR/$gist_id" ]; then
            git clone -q "https://gist.github.com/$gist_id.git" "$GISTS_DIR/$gist_id" 2>/dev/null || true
        fi

        # Create symlink in language directory
        if [ -d "$GISTS_DIR/$gist_id" ] && [ ! -L "$lang_dir/$gist_id" ]; then
            ln -sf "../../gists/$gist_id" "$lang_dir/$gist_id"
        fi

        echo -ne "\r  Processed: $gist_id -> $lang                    "
    done

    echo ""
    success "Gists synced: $(ls -d $GISTS_DIR/*/ 2>/dev/null | wc -l) total"
    success "Languages: $(ls -d $GISTS_BY_LANG_DIR/*/ 2>/dev/null | wc -l)"
}

# ============================================================
# GITHUB REPOS
# ============================================================
sync_github() {
    log "=== Syncing GitHub Repos ==="
    mkdir -p "$GITHUB_DIR"

    # Fetch all repos
    log "Fetching GitHub repos..."
    local all_repos="[]"
    local page=1

    while true; do
        local response=$(curl -s -H "Authorization: token $GITHUB_TOKEN" \
            "https://api.github.com/user/repos?per_page=100&page=$page&type=all")

        local count=$(echo "$response" | jq 'length')
        [ "$count" = "0" ] || [ "$count" = "null" ] && break

        all_repos=$(echo "$all_repos" "$response" | jq -s 'add')
        log "  Page $page: $count repos"
        page=$((page + 1))
        sleep 0.2
    done

    local total=$(echo "$all_repos" | jq 'length')
    log "Total GitHub repos: $total"

    echo "$all_repos" > "$GITHUB_JSON"

    # Clone repos
    log "Cloning GitHub repos..."
    echo "$all_repos" | jq -r '.[].name' | while read -r repo_name; do
        if [ ! -d "$GITHUB_DIR/$repo_name" ]; then
            echo -ne "\r  Cloning: $repo_name                    "
            git clone -q "https://github.com/korczis/$repo_name.git" "$GITHUB_DIR/$repo_name" 2>/dev/null || true
        fi
    done

    echo ""
    success "GitHub repos: $(ls -d $GITHUB_DIR/*/ 2>/dev/null | wc -l)"
}

# ============================================================
# GITLAB REPOS (submodules already exist)
# ============================================================
sync_gitlab() {
    log "=== Syncing GitLab Repos ==="

    # Update existing submodules
    cd "$PROJECT_ROOT"

    log "Updating git submodules..."
    git submodule update --init --recursive 2>/dev/null || true

    # Count gitlab repos in garden
    local gitlab_count=$(find "$GARDEN_DIR" -maxdepth 2 -name ".git" -type d 2>/dev/null | wc -l)
    success "GitLab repos (submodules): $gitlab_count"
}

# ============================================================
# STATS
# ============================================================
show_stats() {
    log "=== Garden Statistics ==="
    echo ""
    echo "  Gists (flat):     $(ls -d $GISTS_DIR/*/ 2>/dev/null | wc -l)"
    echo "  Gists (by lang):  $(ls -d $GISTS_BY_LANG_DIR/*/ 2>/dev/null | wc -l) languages"
    echo "  GitHub repos:     $(ls -d $GITHUB_DIR/*/ 2>/dev/null | wc -l)"
    echo "  GitLab repos:     $(find $GARDEN_DIR -maxdepth 2 -type d -name '.git' 2>/dev/null | wc -l)"
    echo ""

    if [ -d "$GISTS_BY_LANG_DIR" ]; then
        echo "  Languages breakdown:"
        for lang_dir in "$GISTS_BY_LANG_DIR"/*/; do
            local lang=$(basename "$lang_dir")
            local count=$(ls -d "$lang_dir"*/ 2>/dev/null | wc -l)
            printf "    %-20s %d\n" "$lang:" "$count"
        done | sort -t: -k2 -rn | head -15
    fi
}

# ============================================================
# MAIN
# ============================================================
main() {
    log "==========================================="
    log "Garden Full Sync"
    log "==========================================="

    case "${1:-all}" in
        gists)
            sync_gists
            ;;
        github)
            sync_github
            ;;
        gitlab)
            sync_gitlab
            ;;
        stats)
            show_stats
            ;;
        all)
            sync_gists
            sync_github
            sync_gitlab
            show_stats
            ;;
        *)
            echo "Usage: $0 [gists|github|gitlab|stats|all]"
            exit 1
            ;;
    esac

    log "==========================================="
    success "Garden sync complete!"
    log "==========================================="
}

main "$@"
