#!/bin/bash
# =============================================================================
# PRISMATIC PLATFORM - RELEASE INSTALLATION SCRIPT
# =============================================================================
# Automated release installation with proper permissions and security setup
#
# Usage: sudo ./install-release.sh prismatic-0.6.0-20260530.tar.gz /opt/prismatic
# Prerequisites: tar, chown, chmod, openssl
# =============================================================================

set -eu

# =============================================================================
# CONFIGURATION
# =============================================================================

TARBALL="${1:?Usage: $0 <tarball-file> [install-directory]}"
INSTALL_DIR="${2:-/opt/prismatic}"
APP_USER="${APP_USER:-prismatic}"
APP_GROUP="${APP_GROUP:-prismatic}"
BACKUP_EXISTING=true

# Color codes
GREEN='\033[0;32m'
RED='\033[0;31m'
YELLOW='\033[1;33m'
NC='\033[0m'

# =============================================================================
# HELPER FUNCTIONS
# =============================================================================

log_info() {
  echo -e "${GREEN}ℹ️${NC} $*"
}

log_error() {
  echo -e "${RED}❌${NC} $*" >&2
}

log_warn() {
  echo -e "${YELLOW}⚠️${NC} $*"
}

fail() {
  log_error "$*"
  exit 1
}

# =============================================================================
# PRE-FLIGHT CHECKS
# =============================================================================

log_info "Running pre-flight checks..."

# Check if running as root
if [ "$EUID" -ne 0 ]; then
  fail "This script must be run as root (use: sudo $0)"
fi

# Check tarball exists and is readable
if [ ! -f "$TARBALL" ]; then
  fail "Tarball not found: $TARBALL"
fi

# Check required commands
for cmd in tar chown chmod; do
  if ! command -v $cmd &> /dev/null; then
    fail "Required command not found: $cmd"
  fi
done

# Check if user exists
if ! id "$APP_USER" &>/dev/null; then
  log_warn "User '$APP_USER' does not exist - creating..."
  useradd -r -s /bin/bash -d /opt/prismatic "$APP_USER" 2>/dev/null || \
    fail "Failed to create system user '$APP_USER'"
  log_info "Created system user: $APP_USER"
fi

log_info "Pre-flight checks passed"

# =============================================================================
# BACKUP EXISTING INSTALLATION
# =============================================================================

if [ -d "$INSTALL_DIR" ] && [ "$BACKUP_EXISTING" = true ]; then
  BACKUP_DIR="${INSTALL_DIR}-backup-$(date +%Y%m%d-%H%M%S)"
  log_warn "Existing installation found - backing up to: $BACKUP_DIR"
  mv "$INSTALL_DIR" "$BACKUP_DIR"
  log_info "Backup created: $BACKUP_DIR"
fi

# =============================================================================
# EXTRACT RELEASE
# =============================================================================

log_info "Extracting release tarball..."
mkdir -p "$INSTALL_DIR"

if ! tar -xzf "$TARBALL" -C "$INSTALL_DIR"; then
  fail "Failed to extract tarball"
fi

log_info "Release extracted to: $INSTALL_DIR"

# =============================================================================
# SET PERMISSIONS
# =============================================================================

log_info "Setting permissions..."

# Set ownership to app user
chown -R "$APP_USER:$APP_GROUP" "$INSTALL_DIR"

# Set directory permissions (755)
find "$INSTALL_DIR" -type d -exec chmod 755 {} \;

# Set file permissions (644)
find "$INSTALL_DIR" -type f -exec chmod 644 {} \;

# Make scripts executable (755)
for script in bin/prismatic bin/migrate bin/status bin/health; do
  if [ -f "$INSTALL_DIR/$script" ]; then
    chmod 755 "$INSTALL_DIR/$script"
    log_info "  ✓ $script"
  fi
done

# Make ERTS binaries executable
find "$INSTALL_DIR" -path "*erts-*/bin/*" -type f -executable -exec chmod 755 {} \;

log_info "Permissions configured"

# =============================================================================
# CREATE CONFIGURATION FILES
# =============================================================================

log_info "Creating configuration files..."

# Create .env template
ENV_FILE="$INSTALL_DIR/.env.example"
cat > "$ENV_FILE" << 'EOF'
# =============================================================================
# PRISMATIC PLATFORM - ENVIRONMENT CONFIGURATION
# =============================================================================
# Copy this file to .env and update values before starting the application
# source .env before running: set -a; source .env; set +a

# Essential Configuration
export MIX_ENV=prod
export PORT=4000
export BIND_ADDR=0.0.0.0
export PHX_SERVER=true

# Database Configuration (REQUIRED)
export DB_HOST=localhost
export DB_PORT=5432
export DB_USER=prismatic_user
export DB_PASSWORD=secure_password_here
export DB_NAME=prismatic_prod
export DB_SSL=true
export DB_CA_CERT_PATH=/etc/ssl/certs/ca-bundle.crt

# Security (REQUIRED - generate with: openssl rand -base64 32)
export SECRET_KEY_BASE=your_32_byte_base64_string_here
export LIVE_VIEW_SIGNING_SALT=your_16_byte_salt_here

# URL Configuration
export URL_SCHEME=https
export URL_HOST=prismatic.example.com
export URL_PORT=443

# Observability
export OTLP_ENDPOINT=http://localhost:4317
export LOG_LEVEL=info

# Distributed Erlang (optional, for clustering)
# export RELEASE_DISTRIBUTION=name
# export ERLANG_NODENAME=prismatic@node1.example.com
# export RELEASE_COOKIE=your_secure_cookie_here

# LLM Providers
# export ANTHROPIC_API_KEY=sk-...
# export OPENAI_API_KEY=sk-...

# Performance Tuning
export DB_POOL_SIZE=25
export DB_QUEUE_TARGET=50
export ERL_SCHEDULERS=4
EOF

chown "$APP_USER:$APP_GROUP" "$ENV_FILE"
chmod 640 "$ENV_FILE"
log_info "Created configuration template: .env.example"

# Create actual .env if it doesn't exist
if [ ! -f "$INSTALL_DIR/.env" ]; then
  cp "$ENV_FILE" "$INSTALL_DIR/.env"
  log_warn "Created .env from template - UPDATE REQUIRED before starting"
fi

# =============================================================================
# CREATE SYSTEMD SERVICE FILE
# =============================================================================

log_info "Creating systemd service file..."

SYSTEMD_FILE="/etc/systemd/system/prismatic.service"
cat > "$SYSTEMD_FILE" << EOF
[Unit]
Description=Prismatic Platform Release
After=network.target postgresql.service
Wants=postgresql.service

[Service]
Type=notify
User=$APP_USER
Group=$APP_GROUP
WorkingDirectory=$INSTALL_DIR

# Load environment
EnvironmentFile=$INSTALL_DIR/.env

# Start command
ExecStart=$INSTALL_DIR/bin/prismatic start

# Pre-start: Run migrations (comment out if using separate migration step)
# ExecStartPre=$INSTALL_DIR/bin/prismatic eval "Prismatic.Release.migrate()"

# Restart policy
Restart=on-failure
RestartSec=10s
StartLimitInterval=300
StartLimitBurst=5

# Process management
KillMode=process
KillSignal=SIGTERM
TimeoutStopSec=30s

# Resource limits (adjust per your infrastructure)
LimitNOFILE=65536
LimitNPROC=131072

# Security
PrivateTmp=true
NoNewPrivileges=true
ProtectSystem=strict
ProtectHome=yes
ReadWritePaths=$INSTALL_DIR

[Install]
WantedBy=multi-user.target
EOF

chmod 644 "$SYSTEMD_FILE"
systemctl daemon-reload
log_info "Created systemd service: prismatic"

# =============================================================================
# CREATE LOG DIRECTORY
# =============================================================================

log_info "Setting up logging..."
mkdir -p "$INSTALL_DIR/logs"
chown "$APP_USER:$APP_GROUP" "$INSTALL_DIR/logs"
chmod 750 "$INSTALL_DIR/logs"
log_info "Created log directory: $INSTALL_DIR/logs"

# =============================================================================
# VALIDATION
# =============================================================================

log_info "Validating installation..."

# Check essential files exist
for file in bin/prismatic bin/migrate bin/status bin/health; do
  if [ ! -f "$INSTALL_DIR/$file" ]; then
    fail "Validation failed: missing $file"
  fi
done

# Check permissions
if ! [ -x "$INSTALL_DIR/bin/prismatic" ]; then
  fail "Validation failed: bin/prismatic not executable"
fi

# Check .env configured
if grep -q "secure_password_here\|your_32_byte\|your_16_byte" "$INSTALL_DIR/.env"; then
  log_warn "⚠️ Configuration not completed - .env contains placeholder values"
  log_warn "⚠️ Update $INSTALL_DIR/.env before starting the application"
fi

# =============================================================================
# INSTALLATION SUMMARY
# =============================================================================

echo ""
echo "════════════════════════════════════════════════════════════════════════"
echo "PRISMATIC PLATFORM INSTALLATION COMPLETE"
echo "════════════════════════════════════════════════════════════════════════"
echo ""
echo "Installation Details:"
echo "  Install Directory:  $INSTALL_DIR"
echo "  Application User:   $APP_USER:$APP_GROUP"
echo "  Systemd Service:    /etc/systemd/system/prismatic.service"
echo ""
echo "Next Steps:"
echo ""
echo "1. Configure environment variables:"
echo "   ${YELLOW}nano $INSTALL_DIR/.env${NC}"
echo ""
echo "2. Test basic functionality:"
echo "   ${YELLOW}sudo -u $APP_USER $INSTALL_DIR/bin/prismatic eval \"IO.puts(\\\"OK\\\")\"${NC}"
echo ""
echo "3. Run database migrations:"
echo "   ${YELLOW}sudo -u $APP_USER bash -c 'set -a; source $INSTALL_DIR/.env; set +a; $INSTALL_DIR/bin/prismatic eval \"Prismatic.Release.migrate()\"'${NC}"
echo ""
echo "4. Start the application:"
echo "   ${YELLOW}sudo systemctl start prismatic${NC}"
echo "   ${YELLOW}sudo systemctl status prismatic${NC}"
echo ""
echo "5. View logs:"
echo "   ${YELLOW}sudo journalctl -u prismatic -f${NC}"
echo ""
echo "6. Enable auto-start on boot:"
echo "   ${YELLOW}sudo systemctl enable prismatic${NC}"
echo ""
echo "For more information, see: $INSTALL_DIR/DEPLOYMENT_GUIDE.md"
echo "════════════════════════════════════════════════════════════════════════"
echo ""
