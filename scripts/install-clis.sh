#!/bin/bash

################################################################################
# CLI Installation Script
# Installs GitHub CLI, GitLab CLI, and Fly.io CLI with automatic fallback
# Strategy: https:///.claude/cli-installation-strategy.json
################################################################################

set -euo pipefail

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# Configuration
LOCAL_BIN="$HOME/.local/bin"
SCRIPT_VERSION="1.0.0"
LOG_FILE="/tmp/cli-installation-$(date +%s).log"

################################################################################
# Utility Functions
################################################################################

log() {
    echo -e "${BLUE}[$(date +'%Y-%m-%d %H:%M:%S')]${NC} $*" | tee -a "$LOG_FILE"
}

log_success() {
    echo -e "${GREEN}✓${NC} $*" | tee -a "$LOG_FILE"
}

log_error() {
    echo -e "${RED}✗${NC} $*" | tee -a "$LOG_FILE"
}

log_warning() {
    echo -e "${YELLOW}⚠${NC} $*" | tee -a "$LOG_FILE"
}

log_section() {
    echo -e "\n${BLUE}════════════════════════════════════════════${NC}"
    echo -e "${BLUE}$*${NC}"
    echo -e "${BLUE}════════════════════════════════════════════${NC}\n"
}

# Check if command exists
command_exists() {
    command -v "$1" >/dev/null 2>&1
}

# Wait for user confirmation
confirm() {
    local prompt="$1"
    local response
    read -p "$(echo -e ${YELLOW}$prompt${NC}) (y/n) " response
    [[ "$response" =~ ^[Yy]$ ]]
}

# Ensure ~/.local/bin exists and is on PATH
ensure_local_bin() {
    log_section "Ensuring ~/.local/bin setup"

    if [ ! -d "$LOCAL_BIN" ]; then
        log "Creating $LOCAL_BIN"
        mkdir -p "$LOCAL_BIN"
        log_success "Created $LOCAL_BIN"
    else
        log_success "$LOCAL_BIN already exists"
    fi

    # Check if ~/.local/bin is on PATH
    if echo "$PATH" | grep -q "$LOCAL_BIN"; then
        log_success "$LOCAL_BIN is on PATH"
    else
        log_warning "$LOCAL_BIN is NOT on PATH"
        log "Adding to .bashrc..."
        if ! grep -q "export PATH=.*\.local/bin" "$HOME/.bashrc"; then
            echo "export PATH=\"\$HOME/.local/bin:\$PATH\"" >> "$HOME/.bashrc"
            log_success "Added to .bashrc"
            log_warning "Please run: source ~/.bashrc"
        fi
    fi
}

# Verify PATH configuration
verify_path_config() {
    log_section "Verifying PATH Configuration"

    log "Current PATH:"
    echo "$PATH" | tr ':' '\n' | sed 's/^/  /'

    if echo "$PATH" | grep -q "$LOCAL_BIN"; then
        log_success "$LOCAL_BIN is configured on PATH"
        return 0
    else
        log_error "$LOCAL_BIN is NOT on PATH"
        return 1
    fi
}

################################################################################
# GitHub CLI Installation
################################################################################

install_github_cli() {
    log_section "Installing GitHub CLI (gh)"

    if command_exists gh; then
        log_warning "GitHub CLI already installed"
        gh --version
        return 0
    fi

    log "Attempting primary method: apt-get repository..."

    if command_exists apt-get; then
        if command_exists curl; then
            log "Step 1: Adding GitHub CLI GPG key..."
            if curl -fsSL https://cli.github.com/packages/githubcli-archive-keyring.gpg | \
               sudo dd of=/usr/share/keyrings/githubcli-archive-keyring.gpg 2>&1 | tee -a "$LOG_FILE"; then
                log_success "GPG key added"
            else
                log_warning "Failed to add GPG key, continuing anyway..."
            fi

            log "Step 2: Adding GitHub CLI repository..."
            echo "deb [arch=$(dpkg --print-architecture) signed-by=/usr/share/keyrings/githubcli-archive-keyring.gpg] https://cli.github.com/packages focal main" | \
                sudo tee /etc/apt/sources.list.d/github-cli.sources > /dev/null
            log_success "Repository added"

            log "Step 3: Updating package lists..."
            if sudo apt-get update 2>&1 | tee -a "$LOG_FILE" | tail -5; then
                log_success "Package lists updated"
            else
                log_error "Failed to update package lists"
                return 1
            fi

            log "Step 4: Installing GitHub CLI..."
            if sudo apt-get install -y gh 2>&1 | tee -a "$LOG_FILE" | tail -5; then
                log_success "GitHub CLI installed via apt-get"
                gh --version
                return 0
            else
                log_warning "apt-get installation failed, trying fallback..."
            fi
        fi
    fi

    # Fallback: Direct binary download
    log "Attempting fallback method: Direct binary download..."
    install_github_cli_binary
}

install_github_cli_binary() {
    local temp_dir="/tmp/gh-install-$$"
    local version="2.57.0"
    local url="https://github.com/cli/cli/releases/download/v${version}/gh_${version}_linux_amd64.tar.gz"

    mkdir -p "$temp_dir"
    cd "$temp_dir"

    log "Downloading GitHub CLI v${version}..."
    if ! curl -fsSL "$url" -o gh.tar.gz; then
        log_error "Failed to download GitHub CLI"
        rm -rf "$temp_dir"
        return 1
    fi

    log "Extracting..."
    tar xzf gh.tar.gz

    log "Installing to $LOCAL_BIN..."
    cp "gh_${version}_linux_amd64/bin/gh" "$LOCAL_BIN/"
    chmod +x "$LOCAL_BIN/gh"

    rm -rf "$temp_dir"

    log_success "GitHub CLI installed from binary"
    "$LOCAL_BIN/gh" --version
    return 0
}

################################################################################
# GitLab CLI Installation
################################################################################

install_gitlab_cli() {
    log_section "Installing GitLab CLI (glab)"

    if command_exists glab; then
        log_warning "GitLab CLI already installed"
        glab --version
        return 0
    fi

    log "Attempting primary method: Official installer script..."

    if command_exists curl; then
        local temp_dir="/tmp/glab-install-$$"
        mkdir -p "$temp_dir"
        cd "$temp_dir"

        if curl -fsSL https://gitlab.com/gitlab-org/cli/-/raw/main/linux_install.sh | sh 2>&1 | tee -a "$LOG_FILE"; then
            if [ -f ./glab ]; then
                log "Moving glab to $LOCAL_BIN..."
                mv ./glab "$LOCAL_BIN/"
                chmod +x "$LOCAL_BIN/glab"
                log_success "GitLab CLI installed from official installer"
                "$LOCAL_BIN/glab" --version
                rm -rf "$temp_dir"
                return 0
            fi
        fi

        rm -rf "$temp_dir"
        log_warning "Official installer script failed, trying fallback..."
    fi

    # Fallback: Direct binary download
    install_gitlab_cli_binary
}

install_gitlab_cli_binary() {
    local temp_dir="/tmp/glab-binary-$$"
    local version="1.42.0"
    local url="https://gitlab.com/gitlab-org/cli/-/releases/v${version}/downloads/glab_${version}_linux_amd64.tar.gz"

    mkdir -p "$temp_dir"
    cd "$temp_dir"

    log "Downloading GitLab CLI v${version}..."
    if ! curl -fsSL "$url" -o glab.tar.gz; then
        log_error "Failed to download GitLab CLI"
        rm -rf "$temp_dir"
        return 1
    fi

    log "Extracting..."
    tar xzf glab.tar.gz

    log "Installing to $LOCAL_BIN..."
    [ -f ./glab ] && cp ./glab "$LOCAL_BIN/" || cp ./bin/glab "$LOCAL_BIN/" 2>/dev/null || true
    chmod +x "$LOCAL_BIN/glab"

    rm -rf "$temp_dir"

    log_success "GitLab CLI installed from binary"
    "$LOCAL_BIN/glab" --version
    return 0
}

################################################################################
# Fly.io CLI Installation
################################################################################

install_flyio_cli() {
    log_section "Installing Fly.io CLI (flyctl)"

    if command_exists flyctl; then
        log_warning "Fly.io CLI already installed"
        flyctl version
        return 0
    fi

    log "Attempting primary method: Official installer script..."

    if command_exists curl; then
        # Create temporary script file to avoid issues with pipe
        local install_script="/tmp/flyio-install-$$.sh"

        if curl -fsSL https://fly.io/install.sh -o "$install_script"; then
            chmod +x "$install_script"
            if "$install_script" 2>&1 | tee -a "$LOG_FILE"; then
                log_success "Fly.io CLI installed from official installer"

                # Try to find and report flyctl
                if command_exists flyctl; then
                    flyctl version
                    rm -f "$install_script"
                    return 0
                else
                    log_warning "Installer completed but flyctl not found in PATH"
                    # Check common locations
                    if [ -f "$LOCAL_BIN/flyctl" ]; then
                        log_success "Found at $LOCAL_BIN/flyctl"
                        "$LOCAL_BIN/flyctl" version
                        rm -f "$install_script"
                        return 0
                    fi
                fi
            fi
        fi

        rm -f "$install_script"
        log_warning "Official installer script failed, trying fallback..."
    fi

    # Fallback: Direct binary download
    install_flyio_cli_binary
}

install_flyio_cli_binary() {
    local temp_dir="/tmp/flyctl-install-$$"
    local version="0.2.35"
    local url="https://github.com/superfly/flyctl/releases/download/v${version}/flyctl_${version}_linux_amd64.tar.gz"

    mkdir -p "$temp_dir"
    cd "$temp_dir"

    log "Downloading Fly.io CLI v${version}..."
    if ! curl -fsSL "$url" -o flyctl.tar.gz; then
        log_error "Failed to download Fly.io CLI"
        rm -rf "$temp_dir"
        return 1
    fi

    log "Extracting..."
    tar xzf flyctl.tar.gz

    log "Installing to $LOCAL_BIN..."
    [ -f ./flyctl ] && cp ./flyctl "$LOCAL_BIN/" || true
    chmod +x "$LOCAL_BIN/flyctl" 2>/dev/null || true

    rm -rf "$temp_dir"

    log_success "Fly.io CLI installed from binary"
    "$LOCAL_BIN/flyctl" version
    return 0
}

################################################################################
# Verification
################################################################################

verify_installations() {
    log_section "Verifying Installations"

    local all_success=true

    for cli in gh glab flyctl; do
        if command_exists "$cli"; then
            log_success "$cli is installed and on PATH"
            "$cli" --version 2>&1 | head -1
        else
            # Try local bin
            if [ -f "$LOCAL_BIN/$cli" ] && [ -x "$LOCAL_BIN/$cli" ]; then
                log_warning "$cli is in $LOCAL_BIN but not on PATH"
                "$LOCAL_BIN/$cli" --version 2>&1 | head -1
            else
                log_error "$cli is NOT installed"
                all_success=false
            fi
        fi
    done

    if [ "$all_success" = true ]; then
        log_success "All CLIs verified!"
        return 0
    else
        log_error "Some CLIs failed verification"
        return 1
    fi
}

################################################################################
# Health Check
################################################################################

health_check() {
    log_section "Health Check"

    log "Testing all CLIs from PATH..."

    echo ""
    log "GitHub CLI:"
    gh --version 2>&1 || log_error "GitHub CLI test failed"

    echo ""
    log "GitLab CLI:"
    glab --version 2>&1 || log_error "GitLab CLI test failed"

    echo ""
    log "Fly.io CLI:"
    flyctl version 2>&1 || log_error "Fly.io CLI test failed"

    echo ""
    log "All CLIs available simultaneously:"
    gh --version 2>&1 && glab --version 2>&1 && flyctl version 2>&1 && \
        log_success "All CLIs working!" || log_error "Some CLIs failed"
}

################################################################################
# Main
################################################################################

main() {
    echo -e "${BLUE}"
    echo "╔════════════════════════════════════════════════════════════════╗"
    echo "║          CLI Installation Script v${SCRIPT_VERSION}                    ║"
    echo "║   GitHub CLI • GitLab CLI • Fly.io CLI                         ║"
    echo "╚════════════════════════════════════════════════════════════════╝"
    echo -e "${NC}"

    log "Log file: $LOG_FILE"

    # Pre-flight checks
    log_section "Pre-flight Checks"

    [ -d "$LOCAL_BIN" ] && log_success "$LOCAL_BIN exists" || log_warning "$LOCAL_BIN does not exist"
    command_exists curl && log_success "curl available" || log_error "curl required"
    command_exists git && log_success "git available" || log_error "git required"

    ensure_local_bin
    verify_path_config

    # Installation
    log_section "Installation Phase"

    if ! confirm "Proceed with CLI installation?"; then
        log "Installation cancelled by user"
        exit 0
    fi

    install_github_cli || log_error "GitHub CLI installation failed"
    sleep 1

    install_gitlab_cli || log_error "GitLab CLI installation failed"
    sleep 1

    install_flyio_cli || log_error "Fly.io CLI installation failed"
    sleep 1

    # Verification
    verify_installations
    health_check

    # Summary
    log_section "Installation Summary"
    log_success "Installation script completed!"
    echo ""
    log "Log file saved to: $LOG_FILE"
    echo ""
    log "Next steps:"
    log "  1. gh auth login       (authenticate GitHub)"
    log "  2. glab auth login     (authenticate GitLab)"
    log "  3. flyctl auth login   (authenticate Fly.io)"
    echo ""
}

# Handle errors
trap 'log_error "Script interrupted"; exit 1' INT TERM

# Run main
main "$@"
