#!/bin/bash
set -euo pipefail
# Prismatic Platform - Hot Reload File Watcher
# Cross-platform file watching with intelligent reload

set -Eeuo pipefail

# Colors
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
PURPLE='\033[0;35m'
CYAN='\033[0;36m'
NC='\033[0m'

# Configuration
PROJECT_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
WATCH_DIRS=("apps" "config" "lib" "priv")
WATCH_EXTENSIONS=("ex" "exs" "eex" "heex" "leex" "js" "css" "scss")

# Platform detection
PLATFORM=$(uname -s)
RELOAD_DELAY=2  # seconds

print_header() {
    echo -e "\n${BLUE}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${NC}"
    echo -e "${BLUE}  🔥 $1${NC}"
    echo -e "${BLUE}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${NC}\n"
}

print_success() {
    echo -e "${GREEN}✓${NC} $1"
}

print_error() {
    echo -e "${RED}✗${NC} $1"
}

print_warning() {
    echo -e "${YELLOW}⚠${NC} $1"
}

print_info() {
    echo -e "${CYAN}ℹ${NC} $1"
}

print_reload() {
    echo -e "${PURPLE}♻️${NC} $1"
}

detect_file_watcher() {
    print_header "Detecting File Watcher"

    case "$PLATFORM" in
        "Darwin")  # macOS
            if command -v fswatch &> /dev/null; then
                echo "fswatch"
                print_success "Using fswatch (macOS native)"
                return
            fi
            ;;
        "Linux")
            if command -v inotifywait &> /dev/null; then
                echo "inotify"
                print_success "Using inotifywait (Linux native)"
                return
            fi
            ;;
    esac

    # Fallback to polling
    echo "polling"
    print_warning "Using polling fallback (install fswatch/inotify-tools for better performance)"
}

install_dependencies() {
    print_header "Installing Dependencies"

    case "$PLATFORM" in
        "Darwin")
            if ! command -v fswatch &> /dev/null; then
                print_info "Installing fswatch via Homebrew..."
                if command -v brew &> /dev/null; then
                    brew install fswatch
                    print_success "fswatch installed"
                else
                    print_error "Homebrew not found. Please install: brew install fswatch"
                    return 1
                fi
            fi
            ;;
        "Linux")
            if ! command -v inotifywait &> /dev/null; then
                print_info "Installing inotify-tools..."
                if command -v apt-get &> /dev/null; then
                    sudo apt-get update && sudo apt-get install -y inotify-tools
                elif command -v yum &> /dev/null; then
                    sudo yum install -y inotify-tools
                elif command -v pacman &> /dev/null; then
                    sudo pacman -S inotify-tools
                else
                    print_error "Package manager not found. Please install inotify-tools manually."
                    return 1
                fi
                print_success "inotify-tools installed"
            fi
            ;;
        *)
            print_warning "Unsupported platform: $PLATFORM"
            ;;
    esac
}

create_watch_patterns() {
    local patterns=()

    for dir in "${WATCH_DIRS[@]}"; do
        if [ -d "$PROJECT_ROOT/$dir" ]; then
            for ext in "${WATCH_EXTENSIONS[@]}"; do
                patterns+=("$PROJECT_ROOT/$dir/**/*.$ext")
            done
        fi
    done

    echo "${patterns[@]}"
}

reload_application() {
    local changed_file="$1"
    local timestamp=$(date "+%H:%M:%S")

    print_reload "[$timestamp] File changed: $changed_file"

    # Determine reload strategy based on file type
    local file_ext="${changed_file##*.}"
    local reload_needed=false

    case "$file_ext" in
        "ex"|"exs")
            print_info "Elixir file changed - recompiling..."
            reload_needed=true
            ;;
        "eex"|"heex"|"leex")
            print_info "Template file changed - reloading..."
            reload_needed=true
            ;;
        "js"|"css"|"scss")
            print_info "Asset file changed - rebuilding assets..."
            reload_needed=true
            ;;
        "json"|"yml"|"yaml")
            print_info "Configuration file changed - restarting..."
            reload_needed=true
            ;;
    esac

    if [ "$reload_needed" = true ]; then
        # Check if MCP server is available
        if curl -s http://localhost:4000/api/mcp/health > /dev/null 2>&1; then
            print_success "MCP server available - performing hot reload"

            # Use MCP client for intelligent reload
            if [ -f "$PROJECT_ROOT/.env.mcp" ]; then
                source "$PROJECT_ROOT/.env.mcp"
                curl -s -X POST "http://localhost:4000/api/mcp/exec" \
                    -H "Content-Type: application/json" \
                    -H "x-mcp-token: $MCP_TOKEN" \
                    -d "{\"tool\": \"compile_check\", \"args\": {}}" > /dev/null || true
            fi
        else
            print_warning "MCP server not available - using basic reload"
        fi

        # Reload development service if running
        if command -v systemctl &> /dev/null; then
            local service_name="prismatic-dev@$(whoami)"
            if systemctl is-active --quiet "$service_name" 2>/dev/null; then
                print_info "Reloading development service..."
                sudo systemctl reload "$service_name" 2>/dev/null || true
            fi
        fi

        # Trigger Phoenix code reloader
        touch "$PROJECT_ROOT/apps/prismatic_web/lib/prismatic_web/endpoint.ex"

        print_success "Hot reload completed"
    fi
}

watch_with_fswatch() {
    print_header "Starting fswatch (macOS)"

    local patterns=$(create_watch_patterns)

    print_info "Watching directories: ${WATCH_DIRS[*]}"
    print_info "Watching extensions: ${WATCH_EXTENSIONS[*]}"

    fswatch -o "${WATCH_DIRS[@]/#/$PROJECT_ROOT/}" | while read f; do
        # fswatch outputs directory names, find actual changed files
        find "${WATCH_DIRS[@]/#/$PROJECT_ROOT/}" -name "*.ex" -o -name "*.exs" -o -name "*.eex" -o -name "*.heex" -o -name "*.js" -o -name "*.css" -newer /tmp/prismatic_watch_marker 2>/dev/null | while read changed_file; do
            reload_application "$changed_file"
        done
        touch /tmp/prismatic_watch_marker
        sleep $RELOAD_DELAY
    done
}

watch_with_inotify() {
    print_header "Starting inotifywait (Linux)"

    local watch_paths="${WATCH_DIRS[@]/#/$PROJECT_ROOT/}"

    print_info "Watching directories: ${WATCH_DIRS[*]}"
    print_info "Watching extensions: ${WATCH_EXTENSIONS[*]}"

    inotifywait -m -r -e modify,create,move --format '%w%f' $watch_paths | while read changed_file; do
        # Filter by extension
        local file_ext="${changed_file##*.}"
        if [[ " ${WATCH_EXTENSIONS[*]} " =~ " ${file_ext} " ]]; then
            reload_application "$changed_file"
            sleep $RELOAD_DELAY
        fi
    done
}

watch_with_polling() {
    print_header "Starting Polling Watcher"

    print_warning "Using polling - performance may be slower"
    print_info "Consider installing: fswatch (macOS) or inotify-tools (Linux)"

    local last_check=$(date +%s)

    while true; do
        local current_check=$(date +%s)

        for dir in "${WATCH_DIRS[@]}"; do
            if [ -d "$PROJECT_ROOT/$dir" ]; then
                find "$PROJECT_ROOT/$dir" -name "*.ex" -o -name "*.exs" -o -name "*.eex" -o -name "*.heex" -o -name "*.js" -o -name "*.css" -newer /tmp/prismatic_poll_marker 2>/dev/null | while read changed_file; do
                    reload_application "$changed_file"
                done
            fi
        done

        touch /tmp/prismatic_poll_marker
        sleep 3
    done
}

cleanup() {
    print_info "Cleaning up..."
    rm -f /tmp/prismatic_watch_marker /tmp/prismatic_poll_marker
    exit 0
}

main() {
    print_header "Prismatic Platform - Hot Reload Watcher"

    cd "$PROJECT_ROOT"

    # Setup cleanup trap
    trap cleanup INT TERM

    # Install dependencies if needed
    if [ "$1" != "--no-install" ]; then
        install_dependencies
    fi

    # Detect and start appropriate watcher
    local watcher=$(detect_file_watcher)

    print_info "Starting hot reload watcher..."
    print_info "Project: $PROJECT_ROOT"
    print_info "Platform: $PLATFORM"
    print_info "Watcher: $watcher"
    echo ""
    print_warning "Press Ctrl+C to stop watching"
    echo ""

    case "$watcher" in
        "fswatch")
            watch_with_fswatch
            ;;
        "inotify")
            watch_with_inotify
            ;;
        "polling")
            watch_with_polling
            ;;
        *)
            print_error "No suitable file watcher found"
            exit 1
            ;;
    esac
}

# Handle command line arguments
case "$1" in
    "--help"|"-h")
        echo "🔥 Prismatic Platform - Hot Reload Watcher"
        echo ""
        echo "Usage: $0 [options]"
        echo ""
        echo "Options:"
        echo "  --help, -h       Show this help"
        echo "  --no-install     Skip dependency installation"
        echo ""
        echo "Features:"
        echo "  ✓ Cross-platform (macOS/Linux)"
        echo "  ✓ Intelligent file detection"
        echo "  ✓ MCP integration for smart reloads"
        echo "  ✓ Development service integration"
        echo "  ✓ Phoenix code reloader compatibility"
        echo ""
        exit 0
        ;;
    *)
        main "$@"
        ;;
esac