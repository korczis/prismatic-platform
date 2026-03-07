#!/bin/bash
set -euo pipefail
# Garden GitHub Sync Script
# Clones all GitHub repositories and gists to garden directory
# Version: 1.0.0

set -Eeuo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(dirname "$SCRIPT_DIR")"
GARDEN_ROOT="$PROJECT_ROOT/garden"
GITHUB_USERNAME="korczis"

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

log_info() {
    echo -e "${BLUE}[INFO]${NC} $1"
}

log_success() {
    echo -e "${GREEN}[SUCCESS]${NC} $1"
}

log_warning() {
    echo -e "${YELLOW}[WARNING]${NC} $1"
}

log_error() {
    echo -e "${RED}[ERROR]${NC} $1"
}

# Create directories
mkdir -p "$GARDEN_ROOT/github"
mkdir -p "$GARDEN_ROOT/gists"

# Function to clone or update a repository
clone_or_update_repo() {
    local repo_name=$1
    local clone_url=$2
    local target_dir=$3

    if [ -d "$target_dir" ]; then
        log_info "Updating $repo_name..."
        cd "$target_dir"
        git fetch --all --quiet 2>/dev/null || log_warning "Failed to fetch $repo_name"
        git pull --quiet 2>/dev/null || log_warning "Failed to pull $repo_name"
        cd - > /dev/null
    else
        log_info "Cloning $repo_name..."
        git clone --quiet "$clone_url" "$target_dir" 2>/dev/null || log_warning "Failed to clone $repo_name"
    fi
}

# Fetch all repositories with pagination
fetch_github_repos() {
    log_info "Fetching GitHub repositories..."

    local page=1
    local repos_file="$GARDEN_ROOT/.github_repos.json"
    local all_repos="[]"

    while true; do
        log_info "Fetching page $page..."
        local response=$(curl -s "https://api.github.com/users/$GITHUB_USERNAME/repos?per_page=100&page=$page&sort=updated")

        # Check if response is empty array
        if [ "$response" = "[]" ]; then
            break
        fi

        # Merge with existing repos
        all_repos=$(echo "$all_repos $response" | jq -s 'add')

        ((page++))

        # Safety limit
        if [ $page -gt 10 ]; then
            log_warning "Reached page limit (10)"
            break
        fi
    done

    echo "$all_repos" > "$repos_file"
    log_success "Saved $(echo "$all_repos" | jq length) repositories to $repos_file"
}

# Clone all GitHub repositories
clone_github_repos() {
    log_info "Cloning GitHub repositories..."

    local repos_file="$GARDEN_ROOT/.github_repos.json"

    if [ ! -f "$repos_file" ]; then
        fetch_github_repos
    fi

    local count=0
    local total=$(jq length "$repos_file")

    while IFS= read -r repo; do
        local name=$(echo "$repo" | jq -r '.name')
        local clone_url=$(echo "$repo" | jq -r '.clone_url')
        local target_dir="$GARDEN_ROOT/github/$name"

        ((count++))
        echo -ne "\r[${count}/${total}] Processing $name...                    "

        clone_or_update_repo "$name" "$clone_url" "$target_dir"
    done < <(jq -c '.[]' "$repos_file")

    echo ""
    log_success "Processed $count GitHub repositories"
}

# Fetch all gists
fetch_gists() {
    log_info "Fetching gists..."

    local page=1
    local gists_file="$GARDEN_ROOT/.gists.json"
    local all_gists="[]"

    while true; do
        log_info "Fetching gists page $page..."
        local response=$(curl -s "https://api.github.com/users/$GITHUB_USERNAME/gists?per_page=100&page=$page")

        if [ "$response" = "[]" ]; then
            break
        fi

        all_gists=$(echo "$all_gists $response" | jq -s 'add')

        ((page++))

        if [ $page -gt 5 ]; then
            break
        fi
    done

    echo "$all_gists" > "$gists_file"
    log_success "Saved $(echo "$all_gists" | jq length) gists to $gists_file"
}

# Clone all gists
clone_gists() {
    log_info "Cloning gists..."

    local gists_file="$GARDEN_ROOT/.gists.json"

    if [ ! -f "$gists_file" ]; then
        fetch_gists
    fi

    local count=0
    local total=$(jq length "$gists_file")

    while IFS= read -r gist; do
        local id=$(echo "$gist" | jq -r '.id')
        local description=$(echo "$gist" | jq -r '.description // "no-description"' | head -c 50)
        local git_pull_url=$(echo "$gist" | jq -r '.git_pull_url')
        local target_dir="$GARDEN_ROOT/gists/$id"

        ((count++))
        echo -ne "\r[${count}/${total}] Processing gist $id...                    "

        clone_or_update_repo "gist-$id" "$git_pull_url" "$target_dir"
    done < <(jq -c '.[]' "$gists_file")

    echo ""
    log_success "Processed $count gists"
}

# Generate garden catalog
generate_catalog() {
    log_info "Generating garden catalog..."

    local catalog_file="$GARDEN_ROOT/GITHUB_GARDEN_CATALOG.yaml"

    cat > "$catalog_file" << 'EOF'
# GitHub Garden Catalog
# Auto-generated catalog of all GitHub repositories and gists
# Generated: $(date -u +"%Y-%m-%dT%H:%M:%SZ")

github_repositories:
EOF

    if [ -f "$GARDEN_ROOT/.github_repos.json" ]; then
        jq -r '.[] | "  - name: \(.name)\n    url: \(.html_url)\n    language: \(.language // "unknown")\n    stars: \(.stargazers_count)\n    fork: \(.fork)"' "$GARDEN_ROOT/.github_repos.json" >> "$catalog_file"
    fi

    cat >> "$catalog_file" << 'EOF'

gists:
EOF

    if [ -f "$GARDEN_ROOT/.gists.json" ]; then
        jq -r '.[] | "  - id: \(.id)\n    description: \"\(.description // "no description")\"\n    url: \(.html_url)"' "$GARDEN_ROOT/.gists.json" >> "$catalog_file"
    fi

    log_success "Generated catalog at $catalog_file"
}

# Main execution
main() {
    log_info "=========================================="
    log_info "Garden GitHub Sync"
    log_info "=========================================="

    case "${1:-all}" in
        repos)
            fetch_github_repos
            clone_github_repos
            ;;
        gists)
            fetch_gists
            clone_gists
            ;;
        catalog)
            generate_catalog
            ;;
        all)
            fetch_github_repos
            clone_github_repos
            fetch_gists
            clone_gists
            generate_catalog
            ;;
        *)
            echo "Usage: $0 [repos|gists|catalog|all]"
            exit 1
            ;;
    esac

    log_info "=========================================="
    log_success "Garden GitHub Sync Complete!"
    log_info "=========================================="
    log_info "GitHub repos: $GARDEN_ROOT/github/"
    log_info "Gists: $GARDEN_ROOT/gists/"
    log_info "Catalog: $GARDEN_ROOT/GITHUB_GARDEN_CATALOG.yaml"
}

main "$@"
