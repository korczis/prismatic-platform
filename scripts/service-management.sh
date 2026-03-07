#!/bin/bash
set -euo pipefail
# Prismatic Platform - Service Management Script
# Comprehensive rock-solid service deployment and management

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
SERVICE_NAME="prismatic"
DEV_SERVICE_NAME="prismatic-dev"
INSTALL_DIR="/opt/prismatic-platform"
USER="prismatic"
GROUP="prismatic"

# Functions
print_header() {
    echo -e "\n${BLUE}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${NC}"
    echo -e "${BLUE}  🚀 $1${NC}"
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

check_root() {
    if [[ $EUID -ne 0 ]]; then
        print_error "This script must be run as root (use sudo)"
        exit 1
    fi
}

create_user() {
    print_header "Creating Service User"

    if id "$USER" &>/dev/null; then
        print_success "User $USER already exists"
    else
        useradd --system --home-dir "$INSTALL_DIR" --shell /bin/false "$USER"
        print_success "Created system user: $USER"
    fi

    if getent group "$GROUP" &>/dev/null; then
        print_success "Group $GROUP already exists"
    else
        groupadd --system "$GROUP"
        usermod -g "$GROUP" "$USER"
        print_success "Created system group: $GROUP"
    fi
}

build_release() {
    print_header "Building Production Release"

    cd "$PROJECT_ROOT"

    print_info "Setting production environment..."
    export MIX_ENV=prod

    print_info "Getting dependencies..."
    mix deps.get --only prod

    print_info "Compiling assets..."
    if [ -d "apps/prismatic_web/assets" ]; then
        cd apps/prismatic_web/assets
        npm ci --production
        npm run build
        cd "$PROJECT_ROOT"
    fi

    print_info "Compiling application..."
    mix compile --warnings-as-errors

    print_info "Building release..."
    mix release prismatic --overwrite

    print_success "Release built successfully"
}

install_application() {
    print_header "Installing Application"

    # Create installation directory
    mkdir -p "$INSTALL_DIR"
    mkdir -p "$INSTALL_DIR"/{log,tmp,var,config}

    # Copy release
    print_info "Copying release to $INSTALL_DIR..."
    cp -r "$PROJECT_ROOT/_build/prod/rel/prismatic"/* "$INSTALL_DIR/"

    # Copy configuration files
    print_info "Installing configuration..."
    cp "$PROJECT_ROOT/config/runtime.exs" "$INSTALL_DIR/config/" 2>/dev/null || true

    # Copy environment files
    if [ -f "$PROJECT_ROOT/.env.prod" ]; then
        cp "$PROJECT_ROOT/.env.prod" "$INSTALL_DIR/"
    else
        print_warning "Creating default .env.prod file"
        cat > "$INSTALL_DIR/.env.prod" << 'EOF'
# Prismatic Platform - Production Environment
PHX_HOST=localhost
PORT=4000
DATABASE_URL=postgres://prismatic:secret@localhost/prismatic_prod
SECRET_KEY_BASE=$(mix phx.gen.secret)
EOF
    fi

    # Copy MCP environment if exists
    if [ -f "$PROJECT_ROOT/.env.mcp" ]; then
        cp "$PROJECT_ROOT/.env.mcp" "$INSTALL_DIR/"
        print_success "Copied MCP configuration"
    fi

    # Set ownership
    chown -R "$USER:$GROUP" "$INSTALL_DIR"
    chmod +x "$INSTALL_DIR/bin/prismatic"

    print_success "Application installed to $INSTALL_DIR"
}

install_systemd_service() {
    print_header "Installing Systemd Service"

    # Install production service
    cp "$PROJECT_ROOT/systemd/prismatic.service" /etc/systemd/system/
    print_success "Installed production service: /etc/systemd/system/prismatic.service"

    # Install development service template
    cp "$PROJECT_ROOT/systemd/prismatic-dev.service" /etc/systemd/system/
    print_success "Installed development service: /etc/systemd/system/prismatic-dev.service"

    # Reload systemd
    systemctl daemon-reload
    print_success "Systemd daemon reloaded"

    # Enable service
    systemctl enable "$SERVICE_NAME"
    print_success "Service $SERVICE_NAME enabled"
}

setup_database() {
    print_header "Setting Up Database"

    # Check if PostgreSQL is running
    if ! systemctl is-active --quiet postgresql; then
        print_warning "PostgreSQL is not running. Starting..."
        systemctl start postgresql
    fi

    # Create database user and database (as postgres user)
    sudo -u postgres psql -c "CREATE USER prismatic WITH PASSWORD 'secret';" 2>/dev/null || print_info "User prismatic already exists"
    sudo -u postgres psql -c "CREATE DATABASE prismatic_prod OWNER prismatic;" 2>/dev/null || print_info "Database prismatic_prod already exists"
    sudo -u postgres psql -c "GRANT ALL PRIVILEGES ON DATABASE prismatic_prod TO prismatic;" 2>/dev/null || true

    print_success "Database setup completed"
}

run_migrations() {
    print_header "Running Database Migrations"

    cd "$INSTALL_DIR"
    sudo -u "$USER" ./bin/prismatic eval "Prismatic.Release.migrate"

    print_success "Migrations completed"
}

setup_monitoring() {
    print_header "Setting Up Monitoring"

    # Create log rotation
    cat > /etc/logrotate.d/prismatic << 'EOF'
/var/log/prismatic/*.log {
    daily
    missingok
    rotate 30
    compress
    delaycompress
    notifempty
    create 644 prismatic prismatic
    postrotate
        systemctl reload prismatic 2>/dev/null || true
    endscript
}
EOF

    print_success "Log rotation configured"

    # Create monitoring script
    cat > /usr/local/bin/prismatic-health-check << 'EOF'
#!/bin/bash
# Prismatic Platform Health Check Script

SERVICE_NAME="prismatic"
HEALTH_URL="http://localhost:4000/api/health"
MCP_HEALTH_URL="http://localhost:4000/api/mcp/health"

# Check if service is running
if ! systemctl is-active --quiet "$SERVICE_NAME"; then
    echo "CRITICAL: Service $SERVICE_NAME is not running"
    exit 2
fi

# Check HTTP endpoint
HTTP_STATUS=$(curl -s -o /dev/null -w "%{http_code}" "$HEALTH_URL" 2>/dev/null || echo "000")
if [ "$HTTP_STATUS" != "200" ]; then
    echo "WARNING: Health endpoint returned $HTTP_STATUS"
    exit 1
fi

# Check MCP endpoint
MCP_STATUS=$(curl -s -o /dev/null -w "%{http_code}" "$MCP_HEALTH_URL" 2>/dev/null || echo "000")
if [ "$MCP_STATUS" != "200" ]; then
    echo "WARNING: MCP endpoint returned $MCP_STATUS"
    exit 1
fi

echo "OK: All systems operational"
exit 0
EOF

    chmod +x /usr/local/bin/prismatic-health-check
    print_success "Health check script created"

    # Create cron job for health checks
    cat > /etc/cron.d/prismatic-health << 'EOF'
# Prismatic Platform Health Monitoring
*/5 * * * * root /usr/local/bin/prismatic-health-check
EOF

    print_success "Health monitoring configured"
}

start_service() {
    print_header "Starting Service"

    systemctl start "$SERVICE_NAME"

    # Wait for service to start
    sleep 5

    if systemctl is-active --quiet "$SERVICE_NAME"; then
        print_success "Service $SERVICE_NAME started successfully"

        # Show status
        echo ""
        systemctl status "$SERVICE_NAME" --no-pager -l

        # Test endpoints
        echo ""
        print_info "Testing endpoints..."

        sleep 10  # Give more time for startup

        if curl -s http://localhost:4000/api/health >/dev/null; then
            print_success "Health endpoint: ✓ http://localhost:4000/api/health"
        else
            print_warning "Health endpoint: ✗ http://localhost:4000/api/health"
        fi

        if curl -s http://localhost:4000/api/mcp/health >/dev/null; then
            print_success "MCP endpoint: ✓ http://localhost:4000/api/mcp/health"
        else
            print_warning "MCP endpoint: ✗ http://localhost:4000/api/mcp/health"
        fi

    else
        print_error "Failed to start service $SERVICE_NAME"
        echo ""
        print_info "Check logs with: journalctl -u $SERVICE_NAME -f"
        exit 1
    fi
}

create_dev_workflow() {
    print_header "Creating Development Workflow"

    # Create development scripts
    mkdir -p "$PROJECT_ROOT/scripts/dev"

    # Hot reload development script
    cat > "$PROJECT_ROOT/scripts/dev/start-dev-service.sh" << 'EOF'
#!/bin/bash
# Start development service with hot reload

USER=$(whoami)
SERVICE_NAME="prismatic-dev@$USER"

echo "🚀 Starting Prismatic Platform in development mode..."
echo "📁 Working directory: $(pwd)"
echo "👤 User: $USER"
echo "🔧 Service: $SERVICE_NAME"

# Start development service
sudo systemctl start "$SERVICE_NAME"

echo ""
echo "✓ Development service started"
echo ""
echo "📊 Status:"
sudo systemctl status "$SERVICE_NAME" --no-pager -l

echo ""
echo "📝 Follow logs:"
echo "sudo journalctl -u $SERVICE_NAME -f"

echo ""
echo "🛑 Stop service:"
echo "sudo systemctl stop $SERVICE_NAME"
EOF

    chmod +x "$PROJECT_ROOT/scripts/dev/start-dev-service.sh"

    # Service management script
    cat > "$PROJECT_ROOT/scripts/dev/dev-service-ctl.sh" << 'EOF'
#!/bin/bash
# Development service control script

USER=$(whoami)
SERVICE_NAME="prismatic-dev@$USER"

case "$1" in
    start)
        echo "🚀 Starting development service..."
        sudo systemctl start "$SERVICE_NAME"
        ;;
    stop)
        echo "🛑 Stopping development service..."
        sudo systemctl stop "$SERVICE_NAME"
        ;;
    restart)
        echo "🔄 Restarting development service..."
        sudo systemctl restart "$SERVICE_NAME"
        ;;
    status)
        sudo systemctl status "$SERVICE_NAME" --no-pager -l
        ;;
    logs)
        sudo journalctl -u "$SERVICE_NAME" -f
        ;;
    reload)
        echo "♻️ Reloading development service..."
        sudo systemctl reload "$SERVICE_NAME"
        ;;
    *)
        echo "Usage: $0 {start|stop|restart|status|logs|reload}"
        echo ""
        echo "Commands:"
        echo "  start   - Start development service"
        echo "  stop    - Stop development service"
        echo "  restart - Restart development service"
        echo "  status  - Show service status"
        echo "  logs    - Follow service logs"
        echo "  reload  - Hot reload application"
        exit 1
        ;;
esac
EOF

    chmod +x "$PROJECT_ROOT/scripts/dev/dev-service-ctl.sh"

    print_success "Development workflow scripts created"
}

install_production() {
    print_header "Full Production Installation"

    check_root
    create_user
    build_release
    install_application
    install_systemd_service
    setup_database
    run_migrations
    setup_monitoring
    start_service

    print_header "🎉 Installation Complete!"

    echo "Production service is now running!"
    echo ""
    echo "📋 Service Management:"
    echo "  sudo systemctl start $SERVICE_NAME     # Start service"
    echo "  sudo systemctl stop $SERVICE_NAME      # Stop service"
    echo "  sudo systemctl restart $SERVICE_NAME   # Restart service"
    echo "  sudo systemctl status $SERVICE_NAME    # Check status"
    echo "  sudo journalctl -u $SERVICE_NAME -f   # View logs"
    echo ""
    echo "🔍 Health Checks:"
    echo "  curl http://localhost:4000/api/health      # Application health"
    echo "  curl http://localhost:4000/api/mcp/health  # MCP server health"
    echo "  /usr/local/bin/prismatic-health-check      # Full system check"
    echo ""
    echo "📊 Web Interface:"
    echo "  http://localhost:4000                      # Main application"
    echo "  http://localhost:4000/admin               # Admin dashboard"
    echo ""
}

install_development() {
    print_header "Development Service Setup"

    check_root

    # Install development service only
    cp "$PROJECT_ROOT/systemd/prismatic-dev.service" /etc/systemd/system/
    systemctl daemon-reload

    create_dev_workflow

    print_success "Development service installed"
    echo ""
    echo "🛠️ Development Workflow:"
    echo "  ./scripts/dev/start-dev-service.sh        # Start dev service"
    echo "  ./scripts/dev/dev-service-ctl.sh start    # Alternative start"
    echo "  ./scripts/dev/dev-service-ctl.sh logs     # Follow logs"
    echo "  ./scripts/dev/dev-service-ctl.sh reload   # Hot reload"
    echo "  ./scripts/dev/dev-service-ctl.sh stop     # Stop service"
    echo ""
}

case "$1" in
    install-prod)
        install_production
        ;;
    install-dev)
        install_development
        ;;
    build)
        build_release
        ;;
    user)
        check_root
        create_user
        ;;
    *)
        echo "🚀 Prismatic Platform - Service Management"
        echo ""
        echo "Usage: $0 {install-prod|install-dev|build|user}"
        echo ""
        echo "Commands:"
        echo "  install-prod  - Full production installation"
        echo "  install-dev   - Development service setup"
        echo "  build         - Build production release"
        echo "  user          - Create service user only"
        echo ""
        echo "Examples:"
        echo "  sudo $0 install-prod    # Install production service"
        echo "  sudo $0 install-dev     # Install development workflow"
        echo "  $0 build               # Build release only"
        echo ""
        exit 1
        ;;
esac