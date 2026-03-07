#!/bin/bash
set -euo pipefail
# =============================================================================
# Smart Incremental Build System - COSMIC CLEARANCE
# =============================================================================
# Intelligent change detection and dependency-aware compilation
# Only builds what changed and what depends on changes
#
# Authority: COSMIC CLEARANCE Strategic Architecture
# Doctrine: NO MERCY, NO DOUBTS
# Optimization: ~10x faster builds for typical development workflows
# =============================================================================

set -Eeuo pipefail

# Configuration
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"
cd "$PROJECT_ROOT"

# Cache and metadata directories
CACHE_DIR=".build_cache"
METADATA_DIR="$CACHE_DIR/metadata"
DEPS_CACHE="$CACHE_DIR/dependencies"
HASH_CACHE="$CACHE_DIR/hashes"

# Colors
readonly GREEN='\033[0;32m'
readonly BLUE='\033[0;34m'
readonly YELLOW='\033[1;33m'
readonly RED='\033[0;31m'
readonly CYAN='\033[0;36m'
readonly BOLD='\033[1m'
readonly NC='\033[0m'

# Logging
log_info()    { echo -e "${BLUE}[INFO]${NC}    $(date -u +%H:%M:%S) $1"; }
log_success() { echo -e "${GREEN}[SUCCESS]${NC} $(date -u +%H:%M:%S) $1"; }
log_warning() { echo -e "${YELLOW}[WARN]${NC}    $(date -u +%H:%M:%S) $1"; }
log_error()   { echo -e "${RED}[ERROR]${NC}   $(date -u +%H:%M:%S) $1"; }
log_phase()   { echo -e "\n${CYAN}${BOLD}=== $1 ===${NC}\n"; }

# =============================================================================
# DEPENDENCY ANALYSIS
# =============================================================================

# Initialize cache directories
init_cache() {
    mkdir -p "$METADATA_DIR" "$DEPS_CACHE" "$HASH_CACHE"
    log_info "Initialized build cache at $CACHE_DIR"
}

# Generate app dependency graph
generate_dependency_graph() {
    local graph_file="$METADATA_DIR/dependency_graph.json"

    log_info "Generating dependency graph"

    # Create dependency mapping
    declare -A app_deps
    declare -A app_dependents

    # Scan all apps for dependencies
    while IFS= read -r app_dir; do
        local app_name=$(basename "$app_dir")
        local mix_file="$app_dir/mix.exs"

        if [ -f "$mix_file" ]; then
            # Extract dependencies from mix.exs
            local deps=$(grep -E "{\s*:[a-zA-Z_]+.*," "$mix_file" | \
                        grep -E "path:\s*[\"']\.\./" | \
                        sed -E 's/.*{\s*:([a-zA-Z_]+).*path:\s*[\"'\'']\.\.\/([^\"'\'']+)[\"'\''].*/\1:\2/' | \
                        cut -d: -f2 | tr '\n' ' ')

            app_deps["$app_name"]="$deps"

            # Build reverse dependency map
            for dep in $deps; do
                local current_dependents="${app_dependents[$dep]:-}"
                app_dependents["$dep"]="$current_dependents $app_name"
            done
        fi
    done < <(find apps -maxdepth 1 -type d -name "*")

    # Write dependency graph to JSON
    echo "{" > "$graph_file"
    echo "  \"dependencies\": {" >> "$graph_file"

    local first_dep=true
    for app in "${!app_deps[@]}"; do
        if [ "$first_dep" = true ]; then
            first_dep=false
        else
            echo "," >> "$graph_file"
        fi
        echo -n "    \"$app\": [" >> "$graph_file"

        local deps=(${app_deps[$app]})
        local first_item=true
        for dep in "${deps[@]}"; do
            if [ -n "$dep" ]; then
                if [ "$first_item" = true ]; then
                    first_item=false
                else
                    echo -n ", " >> "$graph_file"
                fi
                echo -n "\"$dep\"" >> "$graph_file"
            fi
        done
        echo -n "]" >> "$graph_file"
    done

    echo "" >> "$graph_file"
    echo "  }," >> "$graph_file"
    echo "  \"dependents\": {" >> "$graph_file"

    local first_dep=true
    for app in "${!app_dependents[@]}"; do
        if [ "$first_dep" = true ]; then
            first_dep=false
        else
            echo "," >> "$graph_file"
        fi
        echo -n "    \"$app\": [" >> "$graph_file"

        local dependents=(${app_dependents[$app]})
        local first_item=true
        for dependent in "${dependents[@]}"; do
            if [ -n "$dependent" ]; then
                if [ "$first_item" = true ]; then
                    first_item=false
                else
                    echo -n ", " >> "$graph_file"
                fi
                echo -n "\"$dependent\"" >> "$graph_file"
            fi
        done
        echo -n "]" >> "$graph_file"
    done

    echo "" >> "$graph_file"
    echo "  }" >> "$graph_file"
    echo "}" >> "$graph_file"

    log_success "Dependency graph generated: $graph_file"
}

# Calculate build order respecting dependencies
calculate_build_order() {
    local graph_file="$METADATA_DIR/dependency_graph.json"
    local order_file="$METADATA_DIR/build_order.txt"

    if [ ! -f "$graph_file" ]; then
        generate_dependency_graph
    fi

    log_info "Calculating build order"

    # Use Python for topological sort (more reliable than bash)
    python3 << EOF > "$order_file"
import json
import sys
from collections import defaultdict, deque

# Load dependency graph
with open('$graph_file', 'r') as f:
    graph = json.load(f)

dependencies = graph['dependencies']

# Build adjacency list for topological sort
adj_list = defaultdict(list)
in_degree = defaultdict(int)

# Initialize all apps
all_apps = set()
for app, deps in dependencies.items():
    all_apps.add(app)
    all_apps.update(deps)

for app in all_apps:
    in_degree[app] = 0

# Build graph
for app, deps in dependencies.items():
    for dep in deps:
        adj_list[dep].append(app)
        in_degree[app] += 1

# Topological sort using Kahn's algorithm
queue = deque([app for app in all_apps if in_degree[app] == 0])
build_order = []
level = 0

while queue:
    # Process all apps at current level
    level_apps = []
    next_queue = deque()

    while queue:
        app = queue.popleft()
        level_apps.append(app)

        # Reduce in-degree for dependents
        for neighbor in adj_list[app]:
            in_degree[neighbor] -= 1
            if in_degree[neighbor] == 0:
                next_queue.append(neighbor)

    # Output level
    for app in level_apps:
        print(f"{level}:{app}")

    queue = next_queue
    level += 1

# Check for cycles
remaining = [app for app in all_apps if in_degree[app] > 0]
if remaining:
    print(f"ERROR: Circular dependencies detected: {remaining}", file=sys.stderr)
    sys.exit(1)
EOF

    if [ $? -eq 0 ]; then
        log_success "Build order calculated: $order_file"
    else
        log_error "Failed to calculate build order (circular dependencies?)"
        return 1
    fi
}

# =============================================================================
# CHANGE DETECTION
# =============================================================================

# Calculate file hash for change detection
calculate_file_hash() {
    local file_path=$1
    local hash_file="$HASH_CACHE/$(echo "$file_path" | tr '/' '_').hash"

    if [ -f "$file_path" ]; then
        sha256sum "$file_path" | cut -d' ' -f1 > "$hash_file.new"

        # Compare with previous hash
        if [ -f "$hash_file" ]; then
            if cmp -s "$hash_file" "$hash_file.new"; then
                rm "$hash_file.new"
                return 1  # No change
            fi
        fi

        mv "$hash_file.new" "$hash_file"
        return 0  # Changed
    fi

    return 1  # File doesn't exist
}

# Detect changed apps since last build
detect_changed_apps() {
    local changed_apps_file="$METADATA_DIR/changed_apps.txt"
    local since_commit="${1:-HEAD~1}"

    log_info "Detecting changes since $since_commit"

    # Get list of changed files from git
    local changed_files
    if git rev-parse --verify "$since_commit" >/dev/null 2>&1; then
        changed_files=$(git diff --name-only "$since_commit" HEAD 2>/dev/null || true)
    else
        log_warning "Commit $since_commit not found, checking all files"
        changed_files=$(find apps -name "*.ex" -o -name "*.exs" -o -name "mix.exs")
    fi

    # Extract app names from changed files
    local changed_apps=()
    while IFS= read -r file; do
        if [[ "$file" =~ ^apps/([^/]+)/ ]]; then
            local app_name="${BASH_REMATCH[1]}"
            if [[ ! " ${changed_apps[*]} " =~ " ${app_name} " ]]; then
                changed_apps+=("$app_name")
            fi
        fi
    done <<< "$changed_files"

    # Additional hash-based change detection for more precision
    local hash_changed_apps=()
    for app_dir in apps/*/; do
        if [ -d "$app_dir" ]; then
            local app_name=$(basename "$app_dir")
            local app_changed=false

            # Check mix.exs changes
            if calculate_file_hash "$app_dir/mix.exs"; then
                app_changed=true
            fi

            # Check source file changes
            while IFS= read -r src_file; do
                if calculate_file_hash "$src_file"; then
                    app_changed=true
                    break
                fi
            done < <(find "$app_dir/lib" -name "*.ex" 2>/dev/null || true)

            if [ "$app_changed" = true ]; then
                if [[ ! " ${hash_changed_apps[*]} " =~ " ${app_name} " ]]; then
                    hash_changed_apps+=("$app_name")
                fi
            fi
        fi
    done

    # Combine git and hash-based detection
    local all_changed_apps=("${changed_apps[@]}" "${hash_changed_apps[@]}")
    local unique_changed_apps=($(printf '%s\n' "${all_changed_apps[@]}" | sort -u))

    # Write to file
    printf '%s\n' "${unique_changed_apps[@]}" > "$changed_apps_file"

    if [ ${#unique_changed_apps[@]} -eq 0 ]; then
        log_success "No changes detected"
        return 1
    else
        log_success "Changed apps (${#unique_changed_apps[@]}): ${unique_changed_apps[*]}"
        return 0
    fi
}

# Calculate affected apps (changed + dependents)
calculate_affected_apps() {
    local changed_apps_file="$METADATA_DIR/changed_apps.txt"
    local affected_apps_file="$METADATA_DIR/affected_apps.txt"
    local graph_file="$METADATA_DIR/dependency_graph.json"

    if [ ! -f "$changed_apps_file" ]; then
        log_error "Changed apps file not found"
        return 1
    fi

    if [ ! -f "$graph_file" ]; then
        generate_dependency_graph
    fi

    log_info "Calculating affected apps"

    # Use Python to traverse dependency graph
    python3 << EOF > "$affected_apps_file"
import json
from collections import deque

# Load changed apps
with open('$changed_apps_file', 'r') as f:
    changed_apps = [line.strip() for line in f if line.strip()]

# Load dependency graph
with open('$graph_file', 'r') as f:
    graph = json.load(f)

dependents = graph['dependents']

# BFS to find all affected apps
affected = set(changed_apps)
queue = deque(changed_apps)

while queue:
    app = queue.popleft()
    if app in dependents:
        for dependent in dependents[app]:
            if dependent not in affected:
                affected.add(dependent)
                queue.append(dependent)

# Output affected apps
for app in sorted(affected):
    print(app)
EOF

    local num_affected=$(wc -l < "$affected_apps_file")
    log_success "Affected apps calculated (${num_affected}): $(tr '\n' ' ' < "$affected_apps_file")"
}

# =============================================================================
# SMART COMPILATION
# =============================================================================

# Compile single app in isolation
compile_app_isolated() {
    local app=$1
    local force=${2:-false}

    log_info "Compiling $app"

    # Check if app exists
    if [ ! -d "apps/$app" ]; then
        log_error "App not found: $app"
        return 1
    fi

    # Create app-specific build directory if needed
    local app_build_dir="_build_smart/$app"

    if [ "$force" = true ]; then
        rm -rf "$app_build_dir"
    fi

    mkdir -p "$app_build_dir"

    cd "apps/$app"

    # Set isolated build path
    export MIX_BUILD_ROOT="$PROJECT_ROOT/$app_build_dir"

    # Get dependencies
    if ! mix deps.get --quiet; then
        log_error "Failed to get dependencies for $app"
        cd "$PROJECT_ROOT"
        return 1
    fi

    # Compile with timeout
    local compile_timeout=300
    if timeout $compile_timeout mix compile --force; then
        log_success "Successfully compiled $app"
        cd "$PROJECT_ROOT"

        # Copy artifacts to main build
        if [ -d "$app_build_dir/dev/lib/$app" ]; then
            mkdir -p "_build/dev/lib"
            cp -r "$app_build_dir/dev/lib/$app" "_build/dev/lib/"
        fi

        return 0
    else
        log_error "Compilation failed for $app (timeout: ${compile_timeout}s)"
        cd "$PROJECT_ROOT"
        return 1
    fi
}

# Parallel compilation of apps at same dependency level
compile_level_parallel() {
    local level=$1
    local apps_at_level=("${@:2}")
    local max_jobs=${MAX_PARALLEL_JOBS:-4}

    if [ ${#apps_at_level[@]} -eq 0 ]; then
        return 0
    fi

    log_info "Compiling dependency level $level (${#apps_at_level[@]} apps)"

    # Create job queue
    local job_pids=()
    local job_count=0

    for app in "${apps_at_level[@]}"; do
        # Wait if we've reached max parallel jobs
        while [ ${#job_pids[@]} -ge $max_jobs ]; do
            local new_pids=()
            for pid in "${job_pids[@]}"; do
                if kill -0 "$pid" 2>/dev/null; then
                    new_pids+=("$pid")
                fi
            done
            job_pids=("${new_pids[@]}")

            if [ ${#job_pids[@]} -ge $max_jobs ]; then
                sleep 1
            fi
        done

        # Start compilation job
        (compile_app_isolated "$app") &
        local pid=$!
        job_pids+=("$pid")

        log_info "Started compilation job for $app (PID: $pid)"
        ((job_count++))
    done

    # Wait for all jobs to complete
    local failed_jobs=0
    for pid in "${job_pids[@]}"; do
        if wait "$pid"; then
            log_info "Compilation job completed successfully (PID: $pid)"
        else
            log_error "Compilation job failed (PID: $pid)"
            ((failed_jobs++))
        fi
    done

    if [ $failed_jobs -eq 0 ]; then
        log_success "Level $level compilation complete (${job_count} apps)"
        return 0
    else
        log_error "Level $level compilation failed ($failed_jobs/$job_count apps failed)"
        return 1
    fi
}

# Main smart compilation function
smart_compile() {
    local force_rebuild=${1:-false}
    local since_commit=${2:-HEAD~1}

    log_phase "🧠 Smart Incremental Compilation"

    # Initialize cache
    init_cache

    # Generate or update dependency information
    generate_dependency_graph
    calculate_build_order

    # Detect changes
    if ! detect_changed_apps "$since_commit" && [ "$force_rebuild" != true ]; then
        log_success "✅ No changes detected - skipping compilation"
        return 0
    fi

    # Calculate affected apps
    calculate_affected_apps

    # Load build order and filter for affected apps
    local affected_apps=()
    if [ -f "$METADATA_DIR/affected_apps.txt" ]; then
        while IFS= read -r app; do
            if [ -n "$app" ]; then
                affected_apps+=("$app")
            fi
        done < "$METADATA_DIR/affected_apps.txt"
    fi

    if [ ${#affected_apps[@]} -eq 0 ]; then
        log_success "✅ No affected apps to compile"
        return 0
    fi

    log_info "🎯 Will compile ${#affected_apps[@]} affected apps: ${affected_apps[*]}"

    # Group apps by dependency level and compile in order
    declare -A level_apps
    if [ -f "$METADATA_DIR/build_order.txt" ]; then
        while IFS=':' read -r level app; do
            if [[ " ${affected_apps[*]} " =~ " ${app} " ]]; then
                level_apps[$level]+="$app "
            fi
        done < "$METADATA_DIR/build_order.txt"
    fi

    # Compile each level
    local total_levels=${#level_apps[@]}
    local current_level=1
    local overall_success=true

    for level in $(printf '%s\n' "${!level_apps[@]}" | sort -n); do
        local apps_array=(${level_apps[$level]})

        log_info "📋 Compiling level $level/$total_levels (${#apps_array[@]} apps)"

        if ! compile_level_parallel "$level" "${apps_array[@]}"; then
            log_error "Level $level compilation failed"
            overall_success=false

            # Continue with next level or stop?
            if [ "$CONTINUE_ON_ERROR" = true ]; then
                log_warning "Continuing despite errors (CONTINUE_ON_ERROR=true)"
            else
                break
            fi
        fi

        ((current_level++))
    done

    if [ "$overall_success" = true ]; then
        log_success "🎉 Smart compilation completed successfully"

        # Update last successful build timestamp
        date +%s > "$METADATA_DIR/last_successful_build"

        return 0
    else
        log_error "❌ Smart compilation failed"
        return 1
    fi
}

# =============================================================================
# COMMAND LINE INTERFACE
# =============================================================================

show_help() {
    cat << EOF
Smart Incremental Build System - COSMIC CLEARANCE

USAGE:
    $0 <command> [options]

COMMANDS:
    compile [--force] [--since=COMMIT]  - Smart incremental compilation
    deps                                - Generate dependency graph
    changes [--since=COMMIT]           - Detect changed apps
    affected                           - Calculate affected apps
    order                              - Calculate build order
    clean                              - Clean build cache
    status                             - Show build status
    help                               - Show this help

OPTIONS:
    --force                 - Force rebuild of all affected apps
    --since=COMMIT         - Check changes since specific commit (default: HEAD~1)
    --parallel=N           - Max parallel compilation jobs (default: 4)
    --continue-on-error    - Continue compilation even if some apps fail

EXAMPLES:
    $0 compile                     # Smart incremental build
    $0 compile --force             # Force rebuild affected apps
    $0 compile --since=HEAD~5      # Check changes since 5 commits ago
    $0 changes                     # Show what changed
    $0 deps                        # Update dependency graph

PERFORMANCE:
    - ~10x faster builds for typical changes
    - Parallel compilation within dependency levels
    - Intelligent change detection (git + file hashes)
    - Dependency-aware compilation order

AUTHORITY: COSMIC CLEARANCE Strategic Architecture
DOCTRINE: NO MERCY, NO DOUBTS
EOF
}

# Parse command line arguments
COMMAND="${1:-help}"
FORCE_REBUILD=false
SINCE_COMMIT="HEAD~1"
MAX_PARALLEL_JOBS=4
CONTINUE_ON_ERROR=false

# Parse options
while [[ $# -gt 1 ]]; do
    case $2 in
        --force)
            FORCE_REBUILD=true
            shift
            ;;
        --since=*)
            SINCE_COMMIT="${2#*=}"
            shift
            ;;
        --parallel=*)
            MAX_PARALLEL_JOBS="${2#*=}"
            shift
            ;;
        --continue-on-error)
            CONTINUE_ON_ERROR=true
            shift
            ;;
        *)
            shift
            ;;
    esac
done

# Export configuration
export MAX_PARALLEL_JOBS
export CONTINUE_ON_ERROR

# Execute command
case "$COMMAND" in
    compile)
        smart_compile "$FORCE_REBUILD" "$SINCE_COMMIT"
        ;;
    deps)
        init_cache
        generate_dependency_graph
        ;;
    changes)
        init_cache
        detect_changed_apps "$SINCE_COMMIT"
        if [ -f "$METADATA_DIR/changed_apps.txt" ]; then
            echo "Changed apps:"
            cat "$METADATA_DIR/changed_apps.txt"
        fi
        ;;
    affected)
        init_cache
        if [ ! -f "$METADATA_DIR/changed_apps.txt" ]; then
            detect_changed_apps "$SINCE_COMMIT"
        fi
        calculate_affected_apps
        if [ -f "$METADATA_DIR/affected_apps.txt" ]; then
            echo "Affected apps:"
            cat "$METADATA_DIR/affected_apps.txt"
        fi
        ;;
    order)
        init_cache
        calculate_build_order
        if [ -f "$METADATA_DIR/build_order.txt" ]; then
            echo "Build order:"
            cat "$METADATA_DIR/build_order.txt"
        fi
        ;;
    clean)
        rm -rf "$CACHE_DIR"
        log_success "Build cache cleaned"
        ;;
    status)
        init_cache
        echo "Smart Build Status:"
        echo "==================="

        if [ -f "$METADATA_DIR/last_successful_build" ]; then
            local last_build=$(cat "$METADATA_DIR/last_successful_build")
            local last_date=$(date -d "@$last_build" 2>/dev/null || date -r "$last_build" 2>/dev/null || echo "Unknown")
            echo "Last successful build: $last_date"
        else
            echo "Last successful build: Never"
        fi

        if [ -f "$METADATA_DIR/dependency_graph.json" ]; then
            local total_apps=$(ls apps/ | wc -l)
            echo "Total apps: $total_apps"
        fi

        if [ -f "$METADATA_DIR/changed_apps.txt" ]; then
            local changed_count=$(wc -l < "$METADATA_DIR/changed_apps.txt")
            echo "Changed apps: $changed_count"
        fi

        if [ -f "$METADATA_DIR/affected_apps.txt" ]; then
            local affected_count=$(wc -l < "$METADATA_DIR/affected_apps.txt")
            echo "Affected apps: $affected_count"
        fi
        ;;
    help|--help|-h)
        show_help
        ;;
    *)
        log_error "Unknown command: $COMMAND"
        echo
        show_help
        exit 1
        ;;
esac