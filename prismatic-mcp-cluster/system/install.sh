#!/bin/bash
set -e

# Prismatic MCP Cluster Installation Script
# Supports multiple installation methods and platforms

VERSION="1.0.0"
RELEASE_URL="https://github.com/korczis/prismatic-mcp-cluster/releases/download/v${VERSION}/prismatic-mcp-cluster-${VERSION}.tar.gz"
INSTALL_DIR="/opt/prismatic-mcp-cluster"
SERVICE_USER="prismatic-mcp"
SERVICE_GROUP="prismatic-mcp"

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# Logging functions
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

# Check if running as root
check_root() {
    if [[ $EUID -eq 0 ]]; then
        log_info "Running as root - will install system-wide"
        return 0
    else
        log_error "This script must be run as root for system installation"
        echo "Please run: sudo $0"
        exit 1
    fi
}

# Detect OS and package manager
detect_os() {
    if [[ -f /etc/os-release ]]; then
        . /etc/os-release
        OS=$ID
        VER=$VERSION_ID
    else
        log_error "Cannot detect OS version"
        exit 1
    fi

    log_info "Detected OS: $OS $VER"
}

# Install dependencies based on OS
install_dependencies() {
    log_info "Installing dependencies..."

    case $OS in
        ubuntu|debian)
            apt-get update
            apt-get install -y curl wget tar systemd adduser
            ;;
        centos|rhel|fedora)
            if command -v dnf &> /dev/null; then
                dnf install -y curl wget tar systemd adduser
            else
                yum install -y curl wget tar systemd adduser
            fi
            ;;
        arch)
            pacman -Sy --noconfirm curl wget tar systemd
            ;;
        *)
            log_warning "Unknown OS: $OS - you may need to install dependencies manually"
            log_info "Required: curl, wget, tar, systemd"
            ;;
    esac

    log_success "Dependencies installed"
}

# Create service user
create_user() {
    log_info "Creating service user and group..."

    if ! getent group "$SERVICE_GROUP" >/dev/null 2>&1; then
        groupadd --system "$SERVICE_GROUP"
        log_success "Created group: $SERVICE_GROUP"
    else
        log_info "Group $SERVICE_GROUP already exists"
    fi

    if ! getent passwd "$SERVICE_USER" >/dev/null 2>&1; then
        useradd --system --gid "$SERVICE_GROUP" --home "$INSTALL_DIR" \
                --shell /bin/false --create-home "$SERVICE_USER"
        log_success "Created user: $SERVICE_USER"
    else
        log_info "User $SERVICE_USER already exists"
    fi
}

# Download and extract release
download_release() {
    log_info "Downloading Prismatic MCP Cluster v$VERSION..."

    # Create temporary directory
    TEMP_DIR=$(mktemp -d)
    cd "$TEMP_DIR"

    # Download release
    if ! curl -L -o "prismatic-mcp-cluster.tar.gz" "$RELEASE_URL"; then
        log_error "Failed to download release"
        rm -rf "$TEMP_DIR"
        exit 1
    fi

    # Extract to install directory
    log_info "Installing to $INSTALL_DIR..."
    mkdir -p "$INSTALL_DIR"
    tar -xzf "prismatic-mcp-cluster.tar.gz" -C "$INSTALL_DIR" --strip-components=1

    # Set ownership
    chown -R "$SERVICE_USER:$SERVICE_GROUP" "$INSTALL_DIR"

    # Make executable
    chmod +x "$INSTALL_DIR/bin/prismatic_mcp_cluster"

    # Cleanup
    rm -rf "$TEMP_DIR"
    log_success "Release installed to $INSTALL_DIR"
}

# Install systemd service
install_systemd_service() {
    log_info "Installing systemd service..."

    # Copy service file
    cp "$INSTALL_DIR/system/systemd/prismatic-mcp-cluster.service" "/etc/systemd/system/"

    # Reload systemd
    systemctl daemon-reload

    # Enable service
    systemctl enable prismatic-mcp-cluster

    log_success "Systemd service installed and enabled"
}

# Create default configuration
create_configuration() {
    log_info "Creating default configuration..."

    # Create config directory
    mkdir -p /etc/prismatic-mcp-cluster

    # Create default config if it doesn't exist
    if [[ ! -f /etc/prismatic-mcp-cluster/config.exs ]]; then
        cat > /etc/prismatic-mcp-cluster/config.exs << 'EOF'
import Config

# Prismatic MCP Cluster Configuration
config :prismatic_mcp_cluster,
  # HTTP server configuration
  http: [port: 3000],

  # Clustering configuration
  cluster: [
    strategy: :local,  # Change to :dns, :kubernetes, etc. for production
    node_name: "prismatic_mcp_cluster@localhost"
  ]

# Logging configuration
config :logger,
  level: :info,
  backends: [:console]
EOF
        log_success "Created default configuration at /etc/prismatic-mcp-cluster/config.exs"
    else
        log_info "Configuration already exists at /etc/prismatic-mcp-cluster/config.exs"
    fi

    # Create environment file
    if [[ ! -f /etc/default/prismatic-mcp-cluster ]]; then
        cat > /etc/default/prismatic-mcp-cluster << 'EOF'
# Prismatic MCP Cluster Environment Variables
# Override any configuration here

# HTTP server port
PRISMATIC_MCP_CLUSTER_HTTP_PORT=3000

# Log level (debug, info, warn, error)
PRISMATIC_MCP_CLUSTER_LOG_LEVEL=info

# Cluster configuration
PRISMATIC_MCP_CLUSTER_CLUSTER_STRATEGY=local
PRISMATIC_MCP_CLUSTER_NODE_NAME=prismatic_mcp_cluster@localhost

# Security
# PRISMATIC_MCP_CLUSTER_SECRET_KEY_BASE=***REMOVED***-here
# PRISMATIC_MCP_CLUSTER_COOKIE=your-cluster-cookie-here
EOF
        log_success "Created environment file at /etc/default/prismatic-mcp-cluster"
    else
        log_info "Environment file already exists at /etc/default/prismatic-mcp-cluster"
    fi

    chown root:root /etc/prismatic-mcp-cluster/config.exs
    chown root:root /etc/default/prismatic-mcp-cluster
    chmod 644 /etc/prismatic-mcp-cluster/config.exs
    chmod 640 /etc/default/prismatic-mcp-cluster
}

# Create log directories
create_directories() {
    log_info "Creating directories..."

    # Log directory
    mkdir -p /var/log/prismatic-mcp-cluster
    chown "$SERVICE_USER:$SERVICE_GROUP" /var/log/prismatic-mcp-cluster
    chmod 755 /var/log/prismatic-mcp-cluster

    # Runtime directory
    mkdir -p /var/lib/prismatic-mcp-cluster
    chown "$SERVICE_USER:$SERVICE_GROUP" /var/lib/prismatic-mcp-cluster
    chmod 755 /var/lib/prismatic-mcp-cluster

    log_success "Directories created"
}

# Show post-installation instructions
show_instructions() {
    log_success "Installation completed successfully!"
    echo
    echo "=== Post-installation steps ==="
    echo
    echo "1. Edit configuration (optional):"
    echo "   sudo nano /etc/default/prismatic-mcp-cluster"
    echo "   sudo nano /etc/prismatic-mcp-cluster/config.exs"
    echo
    echo "2. Start the service:"
    echo "   sudo systemctl start prismatic-mcp-cluster"
    echo
    echo "3. Check status:"
    echo "   sudo systemctl status prismatic-mcp-cluster"
    echo
    echo "4. View logs:"
    echo "   sudo journalctl -u prismatic-mcp-cluster -f"
    echo
    echo "5. Test MCP endpoint:"
    echo "   curl http://localhost:3000/health"
    echo
    echo "Service will be available at: http://localhost:3000"
    echo
}

# Uninstall function
uninstall() {
    log_info "Uninstalling Prismatic MCP Cluster..."

    # Stop and disable service
    if systemctl is-active --quiet prismatic-mcp-cluster; then
        systemctl stop prismatic-mcp-cluster
    fi
    systemctl disable prismatic-mcp-cluster 2>/dev/null || true

    # Remove service file
    rm -f /etc/systemd/system/prismatic-mcp-cluster.service
    systemctl daemon-reload

    # Remove installation directory
    rm -rf "$INSTALL_DIR"

    # Remove configuration (with confirmation)
    read -p "Remove configuration files? [y/N] " -n 1 -r
    echo
    if [[ $REPLY =~ ^[Yy]$ ]]; then
        rm -rf /etc/prismatic-mcp-cluster
        rm -f /etc/default/prismatic-mcp-cluster
        log_info "Configuration files removed"
    fi

    # Remove logs (with confirmation)
    read -p "Remove log files? [y/N] " -n 1 -r
    echo
    if [[ $REPLY =~ ^[Yy]$ ]]; then
        rm -rf /var/log/prismatic-mcp-cluster
        rm -rf /var/lib/prismatic-mcp-cluster
        log_info "Log files removed"
    fi

    # Remove user (with confirmation)
    read -p "Remove service user $SERVICE_USER? [y/N] " -n 1 -r
    echo
    if [[ $REPLY =~ ^[Yy]$ ]]; then
        userdel "$SERVICE_USER" 2>/dev/null || true
        groupdel "$SERVICE_GROUP" 2>/dev/null || true
        log_info "Service user removed"
    fi

    log_success "Uninstallation completed"
}

# Main function
main() {
    case "${1:-install}" in
        install)
            log_info "Starting Prismatic MCP Cluster installation..."
            check_root
            detect_os
            install_dependencies
            create_user
            download_release
            install_systemd_service
            create_configuration
            create_directories
            show_instructions
            ;;
        uninstall)
            check_root
            uninstall
            ;;
        *)
            echo "Usage: $0 [install|uninstall]"
            echo "  install    - Install Prismatic MCP Cluster (default)"
            echo "  uninstall  - Remove Prismatic MCP Cluster"
            exit 1
            ;;
    esac
}

# Run main function with all arguments
main "$@"