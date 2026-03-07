#!/bin/bash
set -euo pipefail
# Prismatic Platform - Ultimate Development Workflow
# Rock-solid development environment with maximum productivity boost

set -Eeuo pipefail

# Colors
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
PURPLE='\033[0;35m'
CYAN='\033[0;36m'
WHITE='\033[1;37m'
NC='\033[0m'

# Configuration
PROJECT_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
PLATFORM=$(uname -s)
DEV_MODE="auto"  # auto, service, local
MCP_PORT=4000

# ASCII Art Banner
show_banner() {
    echo -e "${CYAN}"
    cat << 'EOF'
    ____       _                        __  _
   / __ \_____(_)________ ___  ____ _   / /_(_)_____
  / /_/ / ___/ / ___/ __ `__ \/ __ `/  / __/ / ___/
 / ____/ /  / (__  ) / / / / / /_/ /  / /_/ / /__
/_/   /_/  /_/____/_/ /_/ /_/\__,_/   \__/_/\___/

🚀 DEVELOPMENT WORKFLOW - MAXIMUM VELOCITY MODE 🚀
EOF
    echo -e "${NC}"
}

print_header() {
    echo -e "\n${BLUE}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${NC}"
    echo -e "${WHITE}  🔥 $1${NC}"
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

print_step() {
    echo -e "${PURPLE}▶${NC} $1"
}

detect_development_mode() {
    print_header "Detecting Development Mode"

    # Check if systemd is available and we're on Linux
    if command -v systemctl &> /dev/null && [ "$PLATFORM" = "Linux" ]; then
        if systemctl list-unit-files | grep -q "prismatic-dev"; then
            echo "service"
            print_success "Systemd service mode available"
            return
        fi
    fi

    # Check if launchd is available and we're on macOS
    if command -v launchctl &> /dev/null && [ "$PLATFORM" = "Darwin" ]; then
        if [ -f "/usr/local/lib/LaunchAgents/com.prismatic.platform.plist" ] ||
           [ -f "$HOME/Library/LaunchAgents/com.prismatic.platform.plist" ]; then
            echo "service"
            print_success "LaunchAgent service mode available"
            return
        fi
    fi

    # Check if we can use Homebrew services on macOS
    if [ "$PLATFORM" = "Darwin" ] && command -v brew &> /dev/null; then
        if brew services list | grep -q "prismatic"; then
            echo "service"
            print_success "Homebrew service mode available"
            return
        fi
    fi

    # Fallback to local mode
    echo "local"
    print_info "Using local development mode"
}

check_dependencies() {
    print_header "Checking Dependencies"

    local missing_deps=()

    # Essential dependencies
    if ! command -v mix &> /dev/null; then
        missing_deps+=("elixir")
    else
        print_success "Elixir $(elixir --version | grep Elixir | cut -d' ' -f2)"
    fi

    if ! command -v node &> /dev/null; then
        missing_deps+=("node")
    else
        print_success "Node.js $(node --version)"
    fi

    if ! command -v psql &> /dev/null; then
        missing_deps+=("postgresql")
    else
        print_success "PostgreSQL $(psql --version | cut -d' ' -f3)"
    fi

    # Platform-specific file watchers
    case "$PLATFORM" in
        "Darwin")
            if ! command -v fswatch &> /dev/null; then
                missing_deps+=("fswatch")
            else
                print_success "fswatch $(fswatch --version | head -n1 | cut -d' ' -f2)"
            fi
            ;;
        "Linux")
            if ! command -v inotifywait &> /dev/null; then
                missing_deps+=("inotify-tools")
            else
                print_success "inotify-tools available"
            fi
            ;;
    esac

    # Optional but recommended
    if ! command -v tmux &> /dev/null; then
        print_warning "tmux not found (recommended for multi-pane development)"
    else
        print_success "tmux $(tmux -V | cut -d' ' -f2)"
    fi

    if [ ${#missing_deps[@]} -ne 0 ]; then
        print_error "Missing dependencies: ${missing_deps[*]}"
        echo ""
        show_installation_instructions "${missing_deps[@]}"
        exit 1
    fi

    print_success "All dependencies satisfied"
}

show_installation_instructions() {
    local deps=("$@")

    print_info "Installation instructions:"
    echo ""

    case "$PLATFORM" in
        "Darwin")
            echo "  Using Homebrew:"
            for dep in "${deps[@]}"; do
                case "$dep" in
                    "elixir") echo "    brew install elixir" ;;
                    "node") echo "    brew install node" ;;
                    "postgresql") echo "    brew install postgresql@14" ;;
                    "fswatch") echo "    brew install fswatch" ;;
                esac
            done
            ;;
        "Linux")
            echo "  Using apt (Ubuntu/Debian):"
            for dep in "${deps[@]}"; do
                case "$dep" in
                    "elixir") echo "    sudo apt install elixir" ;;
                    "node") echo "    sudo apt install nodejs npm" ;;
                    "postgresql") echo "    sudo apt install postgresql postgresql-client" ;;
                    "inotify-tools") echo "    sudo apt install inotify-tools" ;;
                esac
            done
            echo ""
            echo "  Using yum (RHEL/CentOS):"
            for dep in "${deps[@]}"; do
                case "$dep" in
                    "elixir") echo "    sudo yum install elixir" ;;
                    "node") echo "    sudo yum install nodejs npm" ;;
                    "postgresql") echo "    sudo yum install postgresql postgresql-server" ;;
                    "inotify-tools") echo "    sudo yum install inotify-tools" ;;
                esac
            done
            ;;
    esac
}

setup_development_environment() {
    print_header "Setting Up Development Environment"

    cd "$PROJECT_ROOT"

    print_step "Setting development environment..."
    export MIX_ENV=dev

    print_step "Installing Elixir dependencies..."
    mix deps.get

    print_step "Compiling application..."
    if ! mix compile 2>/dev/null; then
        print_warning "Compilation warnings detected - continuing anyway"
        mix compile --warnings-as-errors || true
    else
        print_success "Clean compilation"
    fi

    print_step "Setting up database..."
    if ! mix ecto.create &>/dev/null; then
        print_info "Database already exists"
    else
        print_success "Database created"
    fi

    mix ecto.migrate
    print_success "Database migrations completed"

    if [ -d "apps/prismatic_web/assets" ]; then
        print_step "Installing Node.js dependencies..."
        cd "apps/prismatic_web/assets"
        npm install
        print_success "Node.js dependencies installed"
        cd "$PROJECT_ROOT"
    fi

    if [ -f "scripts/setup-mcp-servers.sh" ]; then
        print_step "Setting up MCP servers..."
        ./scripts/setup-mcp-servers.sh --no-install
        print_success "MCP servers configured"
    fi

    print_success "Development environment ready"
}

start_local_development() {
    print_header "Starting Local Development Mode"

    print_info "Starting Prismatic Platform in local mode..."
    print_info "Project: $PROJECT_ROOT"
    print_info "MCP Port: $MCP_PORT"
    print_info "Environment: development"
    echo ""

    # Start hot reload watcher in background if available
    if [ -f "scripts/hot-reload-watcher.sh" ]; then
        print_step "Starting hot reload watcher..."
        ./scripts/hot-reload-watcher.sh &
        WATCHER_PID=$!
        print_success "Hot reload watcher started (PID: $WATCHER_PID)"
    fi

    # Setup cleanup trap
    cleanup() {
        echo ""
        print_info "Shutting down development environment..."

        if [ -n "$WATCHER_PID" ]; then
            kill $WATCHER_PID 2>/dev/null || true
            print_success "Hot reload watcher stopped"
        fi

        print_success "Development environment stopped"
        exit 0
    }
    trap cleanup INT TERM

    # Start Phoenix server
    print_step "Starting Phoenix server..."
    echo ""
    print_success "🚀 Development server starting..."
    echo ""
    print_info "📊 Web Interface: http://localhost:$MCP_PORT"
    print_info "🔍 Health Check: http://localhost:$MCP_PORT/api/health"
    print_info "🤖 MCP Server: http://localhost:$MCP_PORT/api/mcp/health"
    echo ""
    print_warning "Press Ctrl+C to stop the development server"
    echo ""

    mix phx.server
}

start_service_development() {
    print_header "Starting Service Development Mode"

    local service_name=""
    local service_cmd=""

    case "$PLATFORM" in
        "Darwin")
            if command -v brew &> /dev/null && brew services list | grep -q "prismatic"; then
                service_cmd="brew services"
                service_name="prismatic"
            elif command -v launchctl &> /dev/null; then
                service_cmd="launchctl"
                service_name="com.prismatic.platform"
            fi
            ;;
        "Linux")
            if command -v systemctl &> /dev/null; then
                service_cmd="systemctl"
                service_name="prismatic-dev@$(whoami)"
            fi
            ;;
    esac

    if [ -z "$service_cmd" ] || [ -z "$service_name" ]; then
        print_error "Service mode not available - falling back to local mode"
        start_local_development
        return
    fi

    print_info "Using service: $service_name"
    print_info "Service manager: $service_cmd"

    case "$service_cmd" in
        "brew services")
            print_step "Starting Homebrew service..."
            brew services start "$service_name"
            ;;
        "systemctl")
            print_step "Starting systemd service..."
            sudo systemctl start "$service_name"
            ;;
        "launchctl")
            print_step "Starting LaunchAgent..."
            launchctl load "$HOME/Library/LaunchAgents/${service_name}.plist"
            ;;
    esac

    # Wait for service to start
    sleep 5

    # Check if service is running
    local is_running=false

    case "$service_cmd" in
        "brew services")
            if brew services list | grep "$service_name" | grep -q "started"; then
                is_running=true
            fi
            ;;
        "systemctl")
            if sudo systemctl is-active --quiet "$service_name"; then
                is_running=true
            fi
            ;;
        "launchctl")
            if launchctl list | grep -q "$service_name"; then
                is_running=true
            fi
            ;;
    esac

    if [ "$is_running" = true ]; then
        print_success "Service started successfully"

        # Test endpoints
        sleep 5
        test_endpoints

        # Show service management commands
        echo ""
        print_info "🛠️ Service Management:"
        case "$service_cmd" in
            "brew services")
                echo "  brew services start $service_name     # Start service"
                echo "  brew services stop $service_name      # Stop service"
                echo "  brew services restart $service_name   # Restart service"
                echo "  tail -f /usr/local/var/log/${service_name}.log  # View logs"
                ;;
            "systemctl")
                echo "  sudo systemctl start $service_name    # Start service"
                echo "  sudo systemctl stop $service_name     # Stop service"
                echo "  sudo systemctl restart $service_name  # Restart service"
                echo "  sudo journalctl -u $service_name -f   # View logs"
                ;;
            "launchctl")
                echo "  launchctl load ~/Library/LaunchAgents/${service_name}.plist    # Start"
                echo "  launchctl unload ~/Library/LaunchAgents/${service_name}.plist  # Stop"
                echo "  tail -f ~/Library/Logs/${service_name}.log                     # Logs"
                ;;
        esac

        # Start hot reload watcher
        if [ -f "scripts/hot-reload-watcher.sh" ]; then
            echo ""
            print_step "Starting hot reload watcher for service mode..."
            ./scripts/hot-reload-watcher.sh &
            print_success "Hot reload watcher started"
            echo ""
            print_warning "Press Ctrl+C to stop the hot reload watcher (service will continue running)"

            # Wait for Ctrl+C
            trap 'echo ""; print_success "Hot reload watcher stopped. Service is still running."; exit 0' INT TERM
            wait
        fi

    else
        print_error "Failed to start service - falling back to local mode"
        start_local_development
    fi
}

test_endpoints() {
    print_info "Testing endpoints..."

    # Test health endpoint
    local health_status=$(curl -s -o /dev/null -w "%{http_code}" "http://localhost:$MCP_PORT/api/health" 2>/dev/null || echo "000")
    if [ "$health_status" = "200" ]; then
        print_success "Health endpoint: ✓ http://localhost:$MCP_PORT/api/health"
    else
        print_warning "Health endpoint: ✗ http://localhost:$MCP_PORT/api/health (status: $health_status)"
    fi

    # Test MCP endpoint
    local mcp_status=$(curl -s -o /dev/null -w "%{http_code}" "http://localhost:$MCP_PORT/api/mcp/health" 2>/dev/null || echo "000")
    if [ "$mcp_status" = "200" ]; then
        print_success "MCP endpoint: ✓ http://localhost:$MCP_PORT/api/mcp/health"
    else
        print_warning "MCP endpoint: ✗ http://localhost:$MCP_PORT/api/mcp/health (status: $mcp_status)"
    fi

    # Test web interface
    local web_status=$(curl -s -o /dev/null -w "%{http_code}" "http://localhost:$MCP_PORT" 2>/dev/null || echo "000")
    if [ "$web_status" = "200" ]; then
        print_success "Web interface: ✓ http://localhost:$MCP_PORT"
    else
        print_warning "Web interface: ✗ http://localhost:$MCP_PORT (status: $web_status)"
    fi
}

create_tmux_session() {
    print_header "Creating Tmux Development Session"

    local session_name="prismatic-dev"

    # Kill existing session if it exists
    tmux kill-session -t "$session_name" 2>/dev/null || true

    # Create new session
    tmux new-session -d -s "$session_name" -c "$PROJECT_ROOT"

    # Window 0: Main development
    tmux rename-window -t "$session_name:0" "main"
    tmux send-keys -t "$session_name:0" "echo 'Prismatic Platform - Main Development Window'" C-m
    tmux send-keys -t "$session_name:0" "mix phx.server" C-m

    # Window 1: Hot reload watcher
    tmux new-window -t "$session_name" -n "watcher" -c "$PROJECT_ROOT"
    tmux send-keys -t "$session_name:watcher" "echo 'Hot Reload Watcher'" C-m
    tmux send-keys -t "$session_name:watcher" "./scripts/hot-reload-watcher.sh" C-m

    # Window 2: Testing
    tmux new-window -t "$session_name" -n "test" -c "$PROJECT_ROOT"
    tmux send-keys -t "$session_name:test" "echo 'Testing Window - Run: mix test'" C-m

    # Window 3: Database
    tmux new-window -t "$session_name" -n "db" -c "$PROJECT_ROOT"
    tmux send-keys -t "$session_name:db" "echo 'Database Window - Run: psql prismatic_dev'" C-m

    # Window 4: Logs
    tmux new-window -t "$session_name" -n "logs" -c "$PROJECT_ROOT"
    tmux send-keys -t "$session_name:logs" "echo 'Logs and Monitoring'" C-m
    tmux send-keys -t "$session_name:logs" "tail -f log/dev.log" C-m

    # Attach to session
    print_success "Tmux session '$session_name' created"
    print_info "Attaching to session..."

    tmux attach-session -t "$session_name"
}

show_status() {
    print_header "Development Environment Status"

    # Check if application is running
    local health_status=$(curl -s -o /dev/null -w "%{http_code}" "http://localhost:$MCP_PORT/api/health" 2>/dev/null || echo "000")

    if [ "$health_status" = "200" ]; then
        print_success "Application: RUNNING"
        test_endpoints
    else
        print_warning "Application: NOT RUNNING"
    fi

    # Check services
    case "$PLATFORM" in
        "Darwin")
            if command -v brew &> /dev/null; then
                echo ""
                print_info "Homebrew services:"
                brew services list | grep prismatic || print_info "No Prismatic Homebrew services found"
            fi
            ;;
        "Linux")
            if command -v systemctl &> /dev/null; then
                echo ""
                print_info "Systemd services:"
                systemctl --user list-units | grep prismatic || print_info "No Prismatic systemd services found"
            fi
            ;;
    esac

    # Check tmux sessions
    if command -v tmux &> /dev/null; then
        echo ""
        print_info "Tmux sessions:"
        tmux list-sessions 2>/dev/null | grep prismatic || print_info "No Prismatic tmux sessions found"
    fi
}

main() {
    show_banner

    case "${1:-start}" in
        "start")
            check_dependencies
            setup_development_environment

            local mode=$(detect_development_mode)
            case "$mode" in
                "service")
                    start_service_development
                    ;;
                "local"|*)
                    start_local_development
                    ;;
            esac
            ;;
        "service")
            check_dependencies
            setup_development_environment
            start_service_development
            ;;
        "local")
            check_dependencies
            setup_development_environment
            start_local_development
            ;;
        "tmux")
            check_dependencies
            setup_development_environment
            create_tmux_session
            ;;
        "status")
            show_status
            ;;
        "setup")
            check_dependencies
            setup_development_environment
            print_success "Development environment setup completed"
            ;;
        "help"|"--help"|"-h")
            echo "🚀 Prismatic Platform - Development Workflow"
            echo ""
            echo "Usage: $0 [command]"
            echo ""
            echo "Commands:"
            echo "  start     - Auto-detect and start development (default)"
            echo "  service   - Force service mode (systemd/launchd)"
            echo "  local     - Force local mode (mix phx.server)"
            echo "  tmux      - Start in tmux session"
            echo "  status    - Show development environment status"
            echo "  setup     - Setup development environment only"
            echo "  help      - Show this help"
            echo ""
            echo "Features:"
            echo "  ✓ Cross-platform (macOS/Linux)"
            echo "  ✓ Auto-detection of best development mode"
            echo "  ✓ Hot reload with file watching"
            echo "  ✓ MCP server integration"
            echo "  ✓ Service management (systemd/launchd/Homebrew)"
            echo "  ✓ Tmux session management"
            echo "  ✓ Health monitoring"
            echo ""
            ;;
        *)
            print_error "Unknown command: $1"
            echo ""
            echo "Use: $0 help"
            exit 1
            ;;
    esac
}

# Run main function with all arguments
main "$@"