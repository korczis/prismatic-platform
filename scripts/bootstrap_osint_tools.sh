#!/bin/sh
set -euo pipefail
# ============================================================================
# PRISMATIC OSINT TOOLS BOOTSTRAP SCRIPT
# ============================================================================
# Version: 1.0.0
# Purpose: Install OSINT tools to bin/external/
# Usage: ./scripts/bootstrap_osint_tools.sh
#
# REQUIREMENTS:
# - curl or wget
# - tar, unzip
# - No root required
#
# This script is IDEMPOTENT - safe to run multiple times.
# ============================================================================

set -Eeuo pipefail

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# ============================================================================
# CONFIGURATION
# ============================================================================

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
PROJECT_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"
BIN_DIR="$PROJECT_ROOT/bin/external"
CACHE_DIR="$BIN_DIR/.cache"
VERSIONS_FILE="$PROJECT_ROOT/config/osint_tools.versions"

# Counters
INSTALLED=0
SKIPPED=0
FAILED=0
MANUAL=0

# ============================================================================
# UTILITY FUNCTIONS
# ============================================================================

log_info() {
    printf "${BLUE}[INFO]${NC} %s\n" "$1"
}

log_success() {
    printf "${GREEN}[OK]${NC} %s\n" "$1"
}

log_warn() {
    printf "${YELLOW}[WARN]${NC} %s\n" "$1"
}

log_error() {
    printf "${RED}[ERROR]${NC} %s\n" "$1"
}

# Detect OS
get_os() {
    case "$(uname -s)" in
        Darwin*) echo "darwin" ;;
        Linux*)  echo "linux" ;;
        *)       echo "unknown" ;;
    esac
}

# Detect architecture
get_arch() {
    case "$(uname -m)" in
        x86_64)  echo "amd64" ;;
        amd64)   echo "amd64" ;;
        arm64)   echo "arm64" ;;
        aarch64) echo "arm64" ;;
        *)       echo "unknown" ;;
    esac
}

# Check if command exists
has_command() {
    command -v "$1" >/dev/null 2>&1
}

# Download file (curl or wget)
download_file() {
    url="$1"
    output="$2"

    if has_command curl; then
        curl -fsSL "$url" -o "$output"
    elif has_command wget; then
        wget -q "$url" -O "$output"
    else
        log_error "Neither curl nor wget found"
        return 1
    fi
}

# Get version from binary
get_tool_version() {
    tool="$1"
    tool_path="$BIN_DIR/$tool"

    if [ ! -x "$tool_path" ]; then
        echo ""
        return
    fi

    case "$tool" in
        httpx|nuclei|subfinder|naabu|dnsx|katana|tlsx|uncover)
            "$tool_path" -version 2>/dev/null | head -1 | grep -oE '[0-9]+\.[0-9]+\.[0-9]+' | head -1
            ;;
        amass)
            "$tool_path" -version 2>/dev/null | grep -oE 'v[0-9]+\.[0-9]+\.[0-9]+' | head -1 | tr -d 'v'
            ;;
        jq)
            "$tool_path" --version 2>/dev/null | grep -oE '[0-9]+\.[0-9]+(\.[0-9]+)?' | head -1
            ;;
        yq)
            "$tool_path" --version 2>/dev/null | grep -oE '[0-9]+\.[0-9]+\.[0-9]+' | head -1
            ;;
        rg)
            "$tool_path" --version 2>/dev/null | head -1 | grep -oE '[0-9]+\.[0-9]+\.[0-9]+' | head -1
            ;;
        gh)
            "$tool_path" --version 2>/dev/null | head -1 | grep -oE '[0-9]+\.[0-9]+\.[0-9]+' | head -1
            ;;
        ffuf)
            "$tool_path" -V 2>/dev/null | grep -oE 'v[0-9]+\.[0-9]+\.[0-9]+' | head -1 | tr -d 'v'
            ;;
        gau)
            "$tool_path" -version 2>/dev/null | grep -oE '[0-9]+\.[0-9]+\.[0-9]+' | head -1
            ;;
        gowitness)
            "$tool_path" version 2>/dev/null | grep -oE '[0-9]+\.[0-9]+\.[0-9]+' | head -1
            ;;
        *)
            echo ""
            ;;
    esac
}

# Create unavailable stub
create_stub() {
    tool="$1"
    version="$2"
    hint="$3"

    cat > "$BIN_DIR/$tool" << EOF
#!/bin/sh
# Stub for $tool - tool not available
# This stub emits a structured signal for the Prismatic OSINT engine

cat << 'SIGNAL'
{
  "type": "tool_unavailable",
  "tool": "$tool",
  "required_version": "$version",
  "hint": "$hint",
  "timestamp": "$(date -u +%Y-%m-%dT%H:%M:%SZ)"
}
SIGNAL

exit 127
EOF
    chmod +x "$BIN_DIR/$tool"
}

# ============================================================================
# INSTALLATION FUNCTIONS
# ============================================================================

install_projectdiscovery_tool() {
    tool="$1"
    version="$2"

    os=$(get_os)
    arch=$(get_arch)

    if [ "$os" = "unknown" ] || [ "$arch" = "unknown" ]; then
        log_warn "$tool: Unsupported platform ($os/$arch)"
        create_stub "$tool" "$version" "Unsupported platform"
        FAILED=$((FAILED + 1))
        return
    fi

    # Check existing version
    current_version=$(get_tool_version "$tool")
    if [ "$current_version" = "$version" ]; then
        log_success "$tool $version already installed"
        SKIPPED=$((SKIPPED + 1))
        return
    fi

    log_info "Installing $tool $version..."

    # ProjectDiscovery uses "macOS" not "darwin" in asset names
    case "$os" in
        darwin) os_name="macOS" ;;
        linux)  os_name="linux" ;;
        *)      os_name="$os" ;;
    esac

    url="https://github.com/projectdiscovery/$tool/releases/download/v$version/${tool}_${version}_${os_name}_${arch}.zip"
    archive="$CACHE_DIR/${tool}_${version}.zip"

    if ! download_file "$url" "$archive"; then
        log_warn "$tool: Download failed from $url"
        create_stub "$tool" "$version" "Download failed - run bootstrap again"
        FAILED=$((FAILED + 1))
        return
    fi

    # Extract
    unzip -o -q "$archive" -d "$CACHE_DIR/${tool}_extract" 2>/dev/null || {
        log_warn "$tool: Extraction failed"
        create_stub "$tool" "$version" "Extraction failed"
        FAILED=$((FAILED + 1))
        return
    }

    # Find and move binary
    if [ -f "$CACHE_DIR/${tool}_extract/$tool" ]; then
        mv "$CACHE_DIR/${tool}_extract/$tool" "$BIN_DIR/$tool"
        chmod +x "$BIN_DIR/$tool"
        rm -rf "$CACHE_DIR/${tool}_extract"
        log_success "$tool $version installed"
        INSTALLED=$((INSTALLED + 1))
    else
        log_warn "$tool: Binary not found in archive"
        create_stub "$tool" "$version" "Binary not found"
        FAILED=$((FAILED + 1))
    fi
}

install_amass() {
    version="$1"
    os=$(get_os)
    arch=$(get_arch)

    current_version=$(get_tool_version "amass")
    if [ "$current_version" = "$version" ]; then
        log_success "amass $version already installed"
        SKIPPED=$((SKIPPED + 1))
        return
    fi

    log_info "Installing amass $version..."

    url="https://github.com/owasp-amass/amass/releases/download/v$version/amass_${os}_${arch}.zip"
    archive="$CACHE_DIR/amass_${version}.zip"

    if ! download_file "$url" "$archive"; then
        log_warn "amass: Download failed"
        create_stub "amass" "$version" "Download failed"
        FAILED=$((FAILED + 1))
        return
    fi

    unzip -o -q "$archive" -d "$CACHE_DIR/amass_extract" 2>/dev/null || {
        log_warn "amass: Extraction failed"
        create_stub "amass" "$version" "Extraction failed"
        FAILED=$((FAILED + 1))
        return
    }

    # Amass extracts to a subdirectory
    if [ -f "$CACHE_DIR/amass_extract/amass_${os}_${arch}/amass" ]; then
        mv "$CACHE_DIR/amass_extract/amass_${os}_${arch}/amass" "$BIN_DIR/amass"
        chmod +x "$BIN_DIR/amass"
        rm -rf "$CACHE_DIR/amass_extract"
        log_success "amass $version installed"
        INSTALLED=$((INSTALLED + 1))
    else
        log_warn "amass: Binary not found in archive"
        create_stub "amass" "$version" "Binary not found"
        FAILED=$((FAILED + 1))
    fi
}

install_jq() {
    version="$1"
    os=$(get_os)
    arch=$(get_arch)

    current_version=$(get_tool_version "jq")
    if [ -n "$current_version" ]; then
        log_success "jq $current_version already installed"
        SKIPPED=$((SKIPPED + 1))
        return
    fi

    log_info "Installing jq $version..."

    # jq naming convention
    case "$os" in
        darwin)
            if [ "$arch" = "arm64" ]; then
                binary_name="jq-macos-arm64"
            else
                binary_name="jq-macos-amd64"
            fi
            ;;
        linux)
            binary_name="jq-linux-amd64"
            ;;
        *)
            log_warn "jq: Unsupported platform"
            create_stub "jq" "$version" "Unsupported platform"
            FAILED=$((FAILED + 1))
            return
            ;;
    esac

    url="https://github.com/jqlang/jq/releases/download/jq-$version/$binary_name"

    if ! download_file "$url" "$BIN_DIR/jq"; then
        log_warn "jq: Download failed"
        create_stub "jq" "$version" "Download failed"
        FAILED=$((FAILED + 1))
        return
    fi

    chmod +x "$BIN_DIR/jq"
    log_success "jq $version installed"
    INSTALLED=$((INSTALLED + 1))
}

install_yq() {
    version="$1"
    os=$(get_os)
    arch=$(get_arch)

    current_version=$(get_tool_version "yq")
    if [ "$current_version" = "$version" ]; then
        log_success "yq $version already installed"
        SKIPPED=$((SKIPPED + 1))
        return
    fi

    log_info "Installing yq $version..."

    binary_name="yq_${os}_${arch}"
    url="https://github.com/mikefarah/yq/releases/download/v$version/$binary_name"

    if ! download_file "$url" "$BIN_DIR/yq"; then
        log_warn "yq: Download failed"
        create_stub "yq" "$version" "Download failed"
        FAILED=$((FAILED + 1))
        return
    fi

    chmod +x "$BIN_DIR/yq"
    log_success "yq $version installed"
    INSTALLED=$((INSTALLED + 1))
}

install_ripgrep() {
    version="$1"
    os=$(get_os)
    arch=$(get_arch)

    current_version=$(get_tool_version "rg")
    if [ "$current_version" = "$version" ]; then
        log_success "ripgrep $version already installed"
        SKIPPED=$((SKIPPED + 1))
        return
    fi

    log_info "Installing ripgrep $version..."

    case "$os" in
        darwin)
            target="x86_64-apple-darwin"
            [ "$arch" = "arm64" ] && target="aarch64-apple-darwin"
            ;;
        linux)
            target="x86_64-unknown-linux-musl"
            ;;
        *)
            log_warn "ripgrep: Unsupported platform"
            create_stub "rg" "$version" "Unsupported platform"
            FAILED=$((FAILED + 1))
            return
            ;;
    esac

    archive_name="ripgrep-$version-$target.tar.gz"
    url="https://github.com/BurntSushi/ripgrep/releases/download/$version/$archive_name"
    archive="$CACHE_DIR/ripgrep_${version}.tar.gz"

    if ! download_file "$url" "$archive"; then
        log_warn "ripgrep: Download failed"
        create_stub "rg" "$version" "Download failed"
        FAILED=$((FAILED + 1))
        return
    fi

    tar -xzf "$archive" -C "$CACHE_DIR" 2>/dev/null || {
        log_warn "ripgrep: Extraction failed"
        create_stub "rg" "$version" "Extraction failed"
        FAILED=$((FAILED + 1))
        return
    }

    if [ -f "$CACHE_DIR/ripgrep-$version-$target/rg" ]; then
        mv "$CACHE_DIR/ripgrep-$version-$target/rg" "$BIN_DIR/rg"
        chmod +x "$BIN_DIR/rg"
        rm -rf "$CACHE_DIR/ripgrep-$version-$target"
        log_success "ripgrep $version installed"
        INSTALLED=$((INSTALLED + 1))
    else
        log_warn "ripgrep: Binary not found"
        create_stub "rg" "$version" "Binary not found"
        FAILED=$((FAILED + 1))
    fi
}

install_gh() {
    version="$1"
    os=$(get_os)
    arch=$(get_arch)

    current_version=$(get_tool_version "gh")
    if [ "$current_version" = "$version" ]; then
        log_success "gh $version already installed"
        SKIPPED=$((SKIPPED + 1))
        return
    fi

    log_info "Installing gh (GitHub CLI) $version..."

    case "$os" in
        darwin) os_name="macOS" ;;
        linux) os_name="linux" ;;
        *)
            log_warn "gh: Unsupported platform"
            create_stub "gh" "$version" "Unsupported platform"
            FAILED=$((FAILED + 1))
            return
            ;;
    esac

    archive_name="gh_${version}_${os_name}_${arch}.tar.gz"
    url="https://github.com/cli/cli/releases/download/v$version/$archive_name"
    archive="$CACHE_DIR/gh_${version}.tar.gz"

    if ! download_file "$url" "$archive"; then
        log_warn "gh: Download failed"
        create_stub "gh" "$version" "Download failed"
        FAILED=$((FAILED + 1))
        return
    fi

    tar -xzf "$archive" -C "$CACHE_DIR" 2>/dev/null || {
        log_warn "gh: Extraction failed"
        create_stub "gh" "$version" "Extraction failed"
        FAILED=$((FAILED + 1))
        return
    }

    if [ -f "$CACHE_DIR/gh_${version}_${os_name}_${arch}/bin/gh" ]; then
        mv "$CACHE_DIR/gh_${version}_${os_name}_${arch}/bin/gh" "$BIN_DIR/gh"
        chmod +x "$BIN_DIR/gh"
        rm -rf "$CACHE_DIR/gh_${version}_${os_name}_${arch}"
        log_success "gh $version installed"
        INSTALLED=$((INSTALLED + 1))
    else
        log_warn "gh: Binary not found"
        create_stub "gh" "$version" "Binary not found"
        FAILED=$((FAILED + 1))
    fi
}

install_ffuf() {
    version="$1"
    os=$(get_os)
    arch=$(get_arch)

    current_version=$(get_tool_version "ffuf")
    if [ "$current_version" = "$version" ]; then
        log_success "ffuf $version already installed"
        SKIPPED=$((SKIPPED + 1))
        return
    fi

    log_info "Installing ffuf $version..."

    archive_name="ffuf_${version}_${os}_${arch}.tar.gz"
    url="https://github.com/ffuf/ffuf/releases/download/v$version/$archive_name"
    archive="$CACHE_DIR/ffuf_${version}.tar.gz"

    if ! download_file "$url" "$archive"; then
        log_warn "ffuf: Download failed"
        create_stub "ffuf" "$version" "Download failed"
        FAILED=$((FAILED + 1))
        return
    fi

    tar -xzf "$archive" -C "$BIN_DIR" ffuf 2>/dev/null || {
        log_warn "ffuf: Extraction failed"
        create_stub "ffuf" "$version" "Extraction failed"
        FAILED=$((FAILED + 1))
        return
    }

    chmod +x "$BIN_DIR/ffuf"
    log_success "ffuf $version installed"
    INSTALLED=$((INSTALLED + 1))
}

install_gau() {
    version="$1"
    os=$(get_os)
    arch=$(get_arch)

    current_version=$(get_tool_version "gau")
    if [ "$current_version" = "$version" ]; then
        log_success "gau $version already installed"
        SKIPPED=$((SKIPPED + 1))
        return
    fi

    log_info "Installing gau $version..."

    archive_name="gau_${version}_${os}_${arch}.tar.gz"
    url="https://github.com/lc/gau/releases/download/v$version/$archive_name"
    archive="$CACHE_DIR/gau_${version}.tar.gz"

    if ! download_file "$url" "$archive"; then
        log_warn "gau: Download failed"
        create_stub "gau" "$version" "Download failed"
        FAILED=$((FAILED + 1))
        return
    fi

    tar -xzf "$archive" -C "$BIN_DIR" gau 2>/dev/null || {
        log_warn "gau: Extraction failed"
        create_stub "gau" "$version" "Extraction failed"
        FAILED=$((FAILED + 1))
        return
    }

    chmod +x "$BIN_DIR/gau"
    log_success "gau $version installed"
    INSTALLED=$((INSTALLED + 1))
}

install_gowitness() {
    version="$1"
    os=$(get_os)
    arch=$(get_arch)

    current_version=$(get_tool_version "gowitness")
    if [ "$current_version" = "$version" ]; then
        log_success "gowitness $version already installed"
        SKIPPED=$((SKIPPED + 1))
        return
    fi

    log_info "Installing gowitness $version..."

    binary_name="gowitness-${version}-${os}-${arch}"
    url="https://github.com/sensepost/gowitness/releases/download/$version/$binary_name"

    if ! download_file "$url" "$BIN_DIR/gowitness"; then
        log_warn "gowitness: Download failed"
        create_stub "gowitness" "$version" "Download failed"
        FAILED=$((FAILED + 1))
        return
    fi

    chmod +x "$BIN_DIR/gowitness"
    log_success "gowitness $version installed"
    INSTALLED=$((INSTALLED + 1))
}

create_manual_stubs() {
    log_info "Creating stubs for manual-install tools..."

    # Python-based tools
    for tool in theHarvester sherlock maigret holehe spiderfoot recon-ng; do
        if ! has_command "$tool"; then
            create_stub "$tool" "latest" "pip install $tool"
            MANUAL=$((MANUAL + 1))
        else
            log_success "$tool found in system PATH"
            SKIPPED=$((SKIPPED + 1))
        fi
    done

    # System tools
    for tool in nmap exiftool pdftotext whois dig; do
        if ! has_command "$tool"; then
            case "$tool" in
                nmap) hint="brew install nmap (macOS) or apt install nmap (Linux)" ;;
                exiftool) hint="brew install exiftool (macOS) or apt install libimage-exiftool-perl (Linux)" ;;
                pdftotext) hint="brew install poppler (macOS) or apt install poppler-utils (Linux)" ;;
                whois) hint="Usually pre-installed on Unix systems" ;;
                dig) hint="Usually pre-installed (part of bind-utils)" ;;
            esac
            create_stub "$tool" "system" "$hint"
            MANUAL=$((MANUAL + 1))
        else
            log_success "$tool found in system PATH"
            SKIPPED=$((SKIPPED + 1))
        fi
    done
}

# ============================================================================
# MAIN
# ============================================================================

main() {
    echo ""
    echo "============================================================================"
    echo "PRISMATIC OSINT TOOLS BOOTSTRAP"
    echo "============================================================================"
    echo ""

    os=$(get_os)
    arch=$(get_arch)
    log_info "Platform: $os/$arch"
    log_info "Project root: $PROJECT_ROOT"
    log_info "Install directory: $BIN_DIR"
    echo ""

    # Create directories
    log_info "Creating directories..."
    mkdir -p "$BIN_DIR"
    mkdir -p "$CACHE_DIR"

    # Load versions
    if [ ! -f "$VERSIONS_FILE" ]; then
        log_error "Versions file not found: $VERSIONS_FILE"
        exit 1
    fi

    # shellcheck disable=SC1090
    . "$VERSIONS_FILE"

    echo ""
    echo "--- Installing ProjectDiscovery Tools ---"
    install_projectdiscovery_tool "httpx" "$HTTPX_VERSION"
    install_projectdiscovery_tool "nuclei" "$NUCLEI_VERSION"
    install_projectdiscovery_tool "subfinder" "$SUBFINDER_VERSION"
    install_projectdiscovery_tool "naabu" "$NAABU_VERSION"
    install_projectdiscovery_tool "dnsx" "$DNSX_VERSION"
    install_projectdiscovery_tool "katana" "$KATANA_VERSION"
    install_projectdiscovery_tool "tlsx" "$TLSX_VERSION"
    install_projectdiscovery_tool "uncover" "$UNCOVER_VERSION"

    echo ""
    echo "--- Installing OWASP Tools ---"
    install_amass "$AMASS_VERSION"

    echo ""
    echo "--- Installing Utility Tools ---"
    install_jq "$JQ_VERSION"
    install_yq "$YQ_VERSION"
    install_ripgrep "$RIPGREP_VERSION"
    install_ffuf "$FFUF_VERSION"
    install_gau "$GAU_VERSION"
    install_gowitness "$GOWITNESS_VERSION"
    install_gh "$GH_VERSION"

    echo ""
    echo "--- Creating Manual-Install Stubs ---"
    create_manual_stubs

    # Clean cache
    log_info "Cleaning download cache..."
    rm -rf "$CACHE_DIR"/*.zip "$CACHE_DIR"/*.tar.gz 2>/dev/null || true

    echo ""
    echo "============================================================================"
    echo "BOOTSTRAP COMPLETE"
    echo "============================================================================"
    echo ""
    printf "${GREEN}Installed:${NC} %d\n" "$INSTALLED"
    printf "${BLUE}Skipped (already installed):${NC} %d\n" "$SKIPPED"
    printf "${YELLOW}Manual install required:${NC} %d\n" "$MANUAL"
    printf "${RED}Failed:${NC} %d\n" "$FAILED"
    echo ""

    if [ "$MANUAL" -gt 0 ]; then
        echo "Manual installation hints:"
        echo "  pip install theHarvester sherlock-project maigret holehe spiderfoot recon-ng"
        echo "  brew install nmap exiftool poppler  # macOS"
        echo "  apt install nmap libimage-exiftool-perl poppler-utils  # Linux"
        echo ""
    fi

    echo "Next steps:"
    echo "  1. Run 'direnv allow' to add bin/external to PATH"
    echo "  2. Verify with: command -v httpx"
    echo ""
}

main "$@"
