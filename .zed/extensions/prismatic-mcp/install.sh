#!/bin/bash

# Prismatic MCP Extension Installer for Zed (Direct HTTP Integration)
# This script installs the Prismatic Platform MCP extension for Zed Editor
# Uses direct HTTP communication - no Node.js proxy required!

set -e

echo "🚀 Prismatic MCP Extension Installer (Direct HTTP)"
echo "=================================================="

# Check prerequisites
check_prerequisites() {
    echo "📋 Checking prerequisites..."

    # Check if Zed is installed
    if ! command -v zed &> /dev/null; then
        echo "❌ Zed editor not found. Please install Zed first: https://zed.dev"
        exit 1
    fi

    # Check Zed version (requires 0.157.0+ for MCP support)
    ZED_VERSION=$(zed --version 2>/dev/null | head -1 | grep -o '[0-9]\+\.[0-9]\+\.[0-9]\+' || echo "0.0.0")
    echo "   Zed version: $ZED_VERSION"

    # Check if curl is installed (required for HTTP requests)
    if ! command -v curl &> /dev/null; then
        echo "❌ curl not found. Please install curl for HTTP requests"
        exit 1
    fi
    echo "   curl version: $(curl --version | head -1)"

    # Check if Rust is installed (for building extension)
    if ! command -v rustc &> /dev/null; then
        echo "⚠️  Rust not found. Installing Rust..."
        curl --proto '=https' --tlsv1.2 -sSf https://sh.rustup.rs | sh -s -- -y
        source ~/.cargo/env
    fi
    echo "   Rust version: $(rustc --version)"

    # Check wasm32-wasip1 target (new name for wasm32-wasi in recent Rust versions)
    if ! rustup target list --installed | grep -q wasm32-wasip1; then
        echo "📦 Installing wasm32-wasip1 target..."
        rustup target add wasm32-wasip1
    fi

    echo "✅ Prerequisites satisfied"
}

# Detect Zed extensions directory
get_zed_extensions_dir() {
    if [[ "$OSTYPE" == "darwin"* ]]; then
        # macOS
        EXTENSIONS_DIR="$HOME/Library/Application Support/Zed/extensions"
    elif [[ "$OSTYPE" == "linux-gnu"* ]]; then
        # Linux
        EXTENSIONS_DIR="$HOME/.config/zed/extensions"
    elif [[ "$OSTYPE" == "msys" ]] || [[ "$OSTYPE" == "cygwin" ]]; then
        # Windows
        EXTENSIONS_DIR="$APPDATA/Zed/extensions"
    else
        echo "❌ Unsupported operating system: $OSTYPE"
        exit 1
    fi

    echo "$EXTENSIONS_DIR"
}

# Build the extension
build_extension() {
    echo "🔨 Building Prismatic MCP extension (Direct HTTP)..."

    # Ensure we're in the right directory
    cd "$(dirname "${BASH_SOURCE[0]}")"

    # Build the Rust extension
    echo "   Building Rust WebAssembly module..."
    cargo build --release --target wasm32-wasip1

    if [ ! -f "target/wasm32-wasip1/release/prismatic_mcp_extension.wasm" ]; then
        echo "❌ Build failed: WebAssembly module not found"
        exit 1
    fi

    # Copy the built WASM file to the extension root
    cp target/wasm32-wasip1/release/prismatic_mcp_extension.wasm extension.wasm

    echo "✅ Extension built successfully ($(du -h extension.wasm | cut -f1))"
}

# Install the extension
install_extension() {
    echo "📦 Installing Prismatic MCP extension..."

    EXTENSIONS_DIR=$(get_zed_extensions_dir)
    TARGET_DIR="$EXTENSIONS_DIR/prismatic-mcp"

    # Create extensions directory if it doesn't exist
    mkdir -p "$EXTENSIONS_DIR"

    # Remove existing installation
    if [ -d "$TARGET_DIR" ]; then
        echo "   Removing existing installation..."
        rm -rf "$TARGET_DIR"
    fi

    # Copy extension files (excluding build artifacts)
    echo "   Copying extension files..."
    mkdir -p "$TARGET_DIR"
    cp extension.toml "$TARGET_DIR/"
    cp extension.wasm "$TARGET_DIR/"
    cp README.md "$TARGET_DIR/"
    cp Cargo.toml "$TARGET_DIR/"
    cp -r src "$TARGET_DIR/"
    if [ -d examples ]; then
        cp -r examples "$TARGET_DIR/"
    fi

    echo "✅ Extension installed to: $TARGET_DIR"
}

# Test the installation
test_installation() {
    echo "🧪 Testing installation..."

    # Test direct HTTP connectivity to Prismatic Platform
    echo "   Testing HTTP connectivity to Prismatic Platform..."

    if curl -s -f --max-time 5 http://localhost:4000/api/mcp/describe > /dev/null; then
        echo "   ✅ Prismatic Platform responding on localhost:4000"

        # Test specific MCP endpoints
        echo "   Testing MCP endpoints..."

        if curl -s -f --max-time 5 http://localhost:4000/api/mcp/tools > /dev/null; then
            echo "   ✅ Tools endpoint accessible"
        else
            echo "   ⚠️  Tools endpoint not responding"
        fi

        if curl -s -f --max-time 5 http://localhost:4000/api/mcp/agent/list > /dev/null; then
            echo "   ✅ Agent registry accessible"
        else
            echo "   ⚠️  Agent registry not responding"
        fi

    else
        echo "   ⚠️  Prismatic Platform not responding (start with: mix phx.server)"
        echo "   ℹ️  This is normal if the platform is not running"
    fi

    # Verify extension files
    EXTENSIONS_DIR=$(get_zed_extensions_dir)
    TARGET_DIR="$EXTENSIONS_DIR/prismatic-mcp"

    if [ -f "$TARGET_DIR/extension.wasm" ]; then
        echo "   ✅ WebAssembly module installed ($(du -h $TARGET_DIR/extension.wasm | cut -f1))"
    else
        echo "   ❌ WebAssembly module missing"
        exit 1
    fi

    if [ -f "$TARGET_DIR/extension.toml" ]; then
        echo "   ✅ Extension manifest installed"
    else
        echo "   ❌ Extension manifest missing"
        exit 1
    fi

    echo "✅ Installation test completed"
}

# Setup environment
setup_environment() {
    echo "🔧 Setting up environment..."

    # Create environment file if it doesn't exist
    ENV_FILE="$HOME/.prismatic-mcp.env"
    if [ ! -f "$ENV_FILE" ]; then
        echo "   Creating $ENV_FILE file..."
        cat > "$ENV_FILE" << 'EOF'
# Prismatic MCP Configuration for Zed Extension

# Required: Prismatic Platform MCP API URL
export PRISMATIC_MCP_URL="http://localhost:4000/api/mcp"

# Optional: Authentication token (leave empty for unauthenticated)
export PRISMATIC_MCP_TOKEN=""

# Optional: Request timeout in seconds (default: 30)
export PRISMATIC_MCP_TIMEOUT="30"

# Optional: Enable debug logging
export PRISMATIC_MCP_DEBUG="false"

# Load this file: source ~/.prismatic-mcp.env
EOF
        echo "   📝 Created $ENV_FILE - edit as needed"
    fi

    # Update Zed settings if possible
    if [[ "$OSTYPE" == "darwin"* ]]; then
        ZED_SETTINGS="$HOME/Library/Application Support/Zed/settings.json"
    else
        ZED_SETTINGS="$HOME/.config/zed/settings.json"
    fi

    if [ -f "$ZED_SETTINGS" ]; then
        echo "   ℹ️  Zed settings found at $ZED_SETTINGS"
        echo "   💡 Consider adding MCP configuration manually"
    else
        echo "   Creating basic Zed settings with MCP configuration..."
        mkdir -p "$(dirname "$ZED_SETTINGS")"
        cat > "$ZED_SETTINGS" << 'EOF'
{
  "context_servers": {
    "prismatic-mcp": {
      "settings": {
        "api_url": "http://localhost:4000/api/mcp",
        "auth_token": "${PRISMATIC_MCP_TOKEN}",
        "timeout": "30",
        "max_concurrent": "4"
      }
    }
  },
  "assistant": {
    "context_servers": ["prismatic-mcp"],
    "debug": false
  }
}
EOF
    fi

    echo "✅ Environment setup completed"
}

# Print usage instructions
print_usage_instructions() {
    echo ""
    echo "🎉 Installation Complete!"
    echo "========================"
    echo ""
    echo "🚀 Next Steps:"
    echo "1. Start Prismatic Platform: cd ../../../ && mix phx.server"
    echo "2. Edit ~/.prismatic-mcp.env to configure authentication if needed"
    echo "3. Restart Zed to load the extension"
    echo "4. Open Agent Panel: Cmd+Shift+A (macOS) / Ctrl+Shift+A (Linux/Windows)"
    echo ""
    echo "🎯 Usage Examples:"
    echo '   • "Analyze code quality of this project"'
    echo '   • "Run tests and show coverage"'
    echo '   • "Execute Credo static analysis"'
    echo '   • "Generate API documentation"'
    echo '   • "Coordinate with other development instances"'
    echo ""
    echo "🔧 Verification:"
    echo "   • Platform health: curl http://localhost:4000/api/mcp/describe"
    echo "   • Tools available: curl http://localhost:4000/api/mcp/tools"
    echo "   • Agent registry: curl http://localhost:4000/api/mcp/agent/list"
    echo ""
    echo "📊 Features Available:"
    echo "   ✅ 18 Production MCP Endpoints"
    echo "   ✅ 192 Specialized Agents"
    echo "   ✅ Real-time Diagnostics"
    echo "   ✅ Multi-instance Coordination"
    echo "   ✅ Direct HTTP Integration (No Proxy!)"
    echo ""
    echo "📚 Documentation:"
    echo "   • Extension: .zed/extensions/prismatic-mcp/README.md"
    echo "   • API Docs: http://localhost:4000/api/docs"
    echo "   • Swagger UI: http://localhost:4000/swaggerui"
    echo ""
    echo "🆘 Troubleshooting:"
    echo "   • Check logs: export PRISMATIC_MCP_DEBUG=true"
    echo "   • Test connectivity: curl http://localhost:4000/api/mcp/describe"
    echo "   • Verify Zed version: zed --version (requires 0.157.0+)"
    echo ""
}

# Check connectivity to Prismatic Platform
check_platform_connectivity() {
    echo "🔗 Checking Prismatic Platform connectivity..."

    PLATFORM_URL="http://localhost:4000"
    MCP_URL="$PLATFORM_URL/api/mcp"

    if curl -s -f --max-time 5 "$PLATFORM_URL" > /dev/null; then
        echo "   ✅ Platform responding at $PLATFORM_URL"

        if curl -s -f --max-time 5 "$MCP_URL/describe" > /dev/null; then
            echo "   ✅ MCP server active at $MCP_URL"

            # Get basic info
            MANIFEST=$(curl -s --max-time 5 "$MCP_URL/describe" | head -c 500)
            if echo "$MANIFEST" | grep -q "prismatic"; then
                echo "   ✅ MCP server identified as Prismatic Platform"
            fi

        else
            echo "   ⚠️  MCP endpoints not accessible (check if /api/mcp routes are configured)"
        fi
    else
        echo "   ⚠️  Platform not responding at $PLATFORM_URL"
        echo "      Start with: cd ../../../ && mix phx.server"
    fi
}

# Main installation flow
main() {
    echo "Starting Prismatic MCP extension installation (Direct HTTP)..."
    echo "No Node.js proxy needed - direct HTTP to Phoenix/Elixir MCP server! 🚀"
    echo ""

    check_prerequisites
    echo ""

    check_platform_connectivity
    echo ""

    build_extension
    echo ""

    install_extension
    echo ""

    test_installation
    echo ""

    setup_environment
    echo ""

    print_usage_instructions
}

# Handle command line arguments
case "${1:-}" in
    --help|-h)
        echo "Prismatic MCP Extension Installer (Direct HTTP Integration)"
        echo ""
        echo "Usage: $0 [options]"
        echo ""
        echo "Options:"
        echo "  --help, -h          Show this help message"
        echo "  --dev              Install as development extension"
        echo "  --uninstall        Uninstall the extension"
        echo "  --test             Test existing installation"
        echo "  --check            Check platform connectivity"
        echo "  --build-only       Only build, don't install"
        echo ""
        echo "Features:"
        echo "  ✅ Direct HTTP integration (no Node.js proxy)"
        echo "  ✅ 18 production MCP endpoints"
        echo "  ✅ 192 specialized agents"
        echo "  ✅ Real-time diagnostics and coordination"
        echo "  ✅ OpenAPI/Swagger integration"
        echo ""
        echo "Note: Uses wasm32-wasip1 target (updated from wasm32-wasi)"
        echo ""
        exit 0
        ;;
    --dev)
        echo "🔧 Installing as development extension..."
        echo "Please use Zed's 'install dev extension' command and select this directory:"
        echo "$(dirname "${BASH_SOURCE[0]}")"
        echo ""
        echo "Steps:"
        echo "1. Open Zed"
        echo "2. Press Cmd+Shift+P (macOS) or Ctrl+Shift+P (Linux/Windows)"
        echo "3. Type 'install dev extension'"
        echo "4. Select: $(dirname "${BASH_SOURCE[0]}")"
        exit 0
        ;;
    --uninstall)
        echo "🗑️  Uninstalling Prismatic MCP extension..."
        EXTENSIONS_DIR=$(get_zed_extensions_dir)
        if [ -d "$EXTENSIONS_DIR/prismatic-mcp" ]; then
            rm -rf "$EXTENSIONS_DIR/prismatic-mcp"
            echo "✅ Extension uninstalled"
        else
            echo "ℹ️  Extension not found"
        fi
        if [ -f "$HOME/.prismatic-mcp.env" ]; then
            echo "🗑️  Remove $HOME/.prismatic-mcp.env manually if desired"
        fi
        exit 0
        ;;
    --test)
        test_installation
        check_platform_connectivity
        exit 0
        ;;
    --check)
        check_platform_connectivity
        exit 0
        ;;
    --build-only)
        check_prerequisites
        build_extension
        echo "✅ Build complete. Extension ready for installation."
        exit 0
        ;;
    *)
        main
        ;;
esac
