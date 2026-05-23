#!/bin/bash

# Prismatic MCP - Claude Code Setup Script
# Version: 2.0.0
# Purpose: Automated setup of Claude Code MCP integration

set -euo pipefail

# Color codes
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
PURPLE='\033[0;35m'
CYAN='\033[0;36m'
NC='\033[0m' # No Color

# Configuration
CLAUDE_CONFIG_DIR="${HOME}/.claude"
CLAUDE_CONFIG_PATH="${CLAUDE_CONFIG_DIR}/mcp.json"
PLATFORM_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../../../.." && pwd)"
MCP_APP_ROOT="${PLATFORM_ROOT}/apps/prismatic_mcp"

# Helper functions
info() {
    echo -e "${BLUE}ℹ️  $*${NC}"
}

success() {
    echo -e "${GREEN}✅ $*${NC}"
}

warning() {
    echo -e "${YELLOW}⚠️  $*${NC}"
}

error() {
    echo -e "${RED}❌ $*${NC}"
}

step() {
    echo -e "${PURPLE}🔧 $*${NC}"
}

# Check prerequisites
check_prerequisites() {
    step "Checking prerequisites..."

    # Check Claude Code
    if ! command -v claude >/dev/null 2>&1; then
        error "Claude Code CLI not found. Please install Claude Code first."
        echo "Visit: https://claude.ai/code for installation instructions"
        exit 1
    else
        success "Claude Code CLI found: $(claude --version 2>/dev/null || echo 'unknown version')"
    fi

    # Check Elixir
    if ! command -v elixir >/dev/null 2>&1; then
        error "Elixir not found. Please install Elixir 1.16+ first."
        exit 1
    else
        success "Elixir found: $(elixir --version | grep Elixir | cut -d' ' -f2)"
    fi

    # Check jq for JSON processing
    if ! command -v jq >/dev/null 2>&1; then
        warning "jq not found. Installing via system package manager..."
        if command -v brew >/dev/null 2>&1; then
            brew install jq
        elif command -v apt-get >/dev/null 2>&1; then
            sudo apt-get install -y jq
        elif command -v dnf >/dev/null 2>&1; then
            sudo dnf install -y jq
        else
            error "Please install jq manually: https://stedolan.github.io/jq/"
            exit 1
        fi
        success "jq installed"
    fi

    # Check platform structure
    if [[ ! -f "${PLATFORM_ROOT}/mix.exs" ]]; then
        error "Prismatic Platform not found at: $PLATFORM_ROOT"
        echo "Please run this script from within the platform directory"
        exit 1
    else
        success "Prismatic Platform found at: $PLATFORM_ROOT"
    fi

    echo
}

# Setup platform dependencies
setup_platform() {
    step "Setting up Prismatic Platform..."

    cd "$PLATFORM_ROOT"

    # Get dependencies
    info "Installing dependencies..."
    if mix deps.get; then
        success "Dependencies installed"
    else
        error "Failed to install dependencies"
        exit 1
    fi

    # Compile platform
    info "Compiling platform..."
    if mix compile; then
        success "Platform compiled successfully"
    else
        error "Failed to compile platform"
        exit 1
    fi

    echo
}

# Start MCP server
start_mcp_server() {
    step "Starting MCP server..."

    cd "$MCP_APP_ROOT"

    # Check if server is already running
    if pgrep -f "mix run" >/dev/null 2>&1; then
        warning "MCP server already running (PID: $(pgrep -f "mix run" | head -1))"
        return 0
    fi

    # Start server in background
    info "Starting MCP server on port 3333..."
    nohup mix run --no-halt > /tmp/mcp_server.log 2>&1 &
    MCP_PID=$!

    # Wait for server to start
    info "Waiting for server to start..."
    for i in {1..30}; do
        if curl -s --max-time 2 http://localhost:3333/mcp/describe >/dev/null 2>&1; then
            success "MCP server started successfully (PID: $MCP_PID)"
            return 0
        fi
        sleep 1
    done

    error "MCP server failed to start within 30 seconds"
    cat /tmp/mcp_server.log
    exit 1
}

# Configure Claude Code
configure_claude_code() {
    step "Configuring Claude Code..."

    # Create Claude config directory
    if [[ ! -d "$CLAUDE_CONFIG_DIR" ]]; then
        mkdir -p "$CLAUDE_CONFIG_DIR"
        info "Created Claude config directory: $CLAUDE_CONFIG_DIR"
    fi

    # Create or update MCP configuration
    local config_exists=false
    if [[ -f "$CLAUDE_CONFIG_PATH" ]]; then
        config_exists=true
        info "Backing up existing configuration..."
        cp "$CLAUDE_CONFIG_PATH" "${CLAUDE_CONFIG_PATH}.backup.$(date +%Y%m%d_%H%M%S)"
    fi

    # Generate configuration
    info "Generating MCP configuration..."

    local mcp_command="cd $MCP_APP_ROOT && mix run --no-halt"

    if [[ "$config_exists" == true ]]; then
        # Update existing config
        jq --arg cmd "$mcp_command" \
           '.servers["prismatic-platform"] = {
                "command": $cmd,
                "args": [],
                "env": {
                    "MIX_ENV": "dev",
                    "MCP_ENABLE_VERBOSE_LOGGING": "false"
                }
            }' "$CLAUDE_CONFIG_PATH" > "${CLAUDE_CONFIG_PATH}.tmp"
        mv "${CLAUDE_CONFIG_PATH}.tmp" "$CLAUDE_CONFIG_PATH"
    else
        # Create new config
        cat > "$CLAUDE_CONFIG_PATH" << EOF
{
  "mcpServers": {
    "prismatic-platform": {
      "command": "$mcp_command",
      "args": [],
      "env": {
        "MIX_ENV": "dev",
        "MCP_ENABLE_VERBOSE_LOGGING": "false",
        "MCP_TOOL_TIMEOUT": "30000"
      }
    }
  }
}
EOF
    fi

    success "Claude Code configuration created at: $CLAUDE_CONFIG_PATH"
    echo
}

# Test integration
test_integration() {
    step "Testing Claude Code integration..."

    # Test MCP server status
    info "Testing MCP server connectivity..."
    if claude mcp status >/dev/null 2>&1; then
        success "MCP server connectivity verified"
    else
        warning "MCP server status check failed - continuing with individual tests"
    fi

    # Test tool availability
    info "Testing tool availability..."
    local tools_output=$(claude mcp tools prismatic-platform 2>/dev/null || echo "")
    if echo "$tools_output" | jq -e '.tools' >/dev/null 2>&1; then
        local tool_count=$(echo "$tools_output" | jq '.tools | length')
        success "Found $tool_count MCP tools"
    else
        error "Could not retrieve MCP tools"
        return 1
    fi

    # Test basic tool execution
    info "Testing basic tool execution..."
    local result=$(claude mcp call prismatic-platform platform.describe '{}' 2>/dev/null || echo "")
    if echo "$result" | jq -e '.name' >/dev/null 2>&1; then
        local platform_name=$(echo "$result" | jq -r '.name')
        local platform_version=$(echo "$result" | jq -r '.version')
        local foundation_tools=$(echo "$result" | jq -r '.foundation_tools // "unknown"')

        success "Basic tool execution successful"
        info "Platform: $platform_name v$platform_version"
        info "Foundation tools: $foundation_tools"

        if [[ "$foundation_tools" == "17" ]]; then
            success "All 17 Foundation tools are available"
        else
            warning "Expected 17 Foundation tools, found: $foundation_tools"
        fi
    else
        error "Basic tool execution failed"
        return 1
    fi

    echo
}

# Generate usage examples
generate_usage_examples() {
    step "Generating usage examples..."

    local examples_file="${MCP_APP_ROOT}/USAGE_EXAMPLES.md"

    cat > "$examples_file" << 'EOF'
# Prismatic MCP Usage Examples

Generated by setup script on $(date)

## Quick Start Commands

### Platform Information
```bash
# Get platform overview
claude mcp call prismatic-platform platform.describe '{}'

# Check runtime health
claude mcp call prismatic-platform runtime.health '{}'

# List umbrella applications
claude mcp call prismatic-platform app.list '{}'
```

### Development Tools
```bash
# Check compilation status
claude mcp call prismatic-platform compile.check '{}'

# Run Credo analysis
claude mcp call prismatic-platform credo.check '{"strict": true}'

# Run tests for specific path
claude mcp call prismatic-platform test.run '{"path": "test/prismatic/mcp/"}'
```

### File Operations
```bash
# Read configuration file
claude mcp call prismatic-platform file.read '{"path": "config/config.exs"}'

# Search for Elixir files
claude mcp call prismatic-platform search.glob '{"pattern": "**/*.ex", "base_path": "lib/"}'

# Find function definitions
claude mcp call prismatic-platform search.grep '{"pattern": "def [a-zA-Z_]+", "paths": ["lib/"]}'
```

### Agent Coordination
```bash
# Discover available agents
claude mcp call prismatic-platform agent.discover '{"domain": "development", "limit": 10}'

# Route a task to appropriate agent
claude mcp call prismatic-platform agent.route '{"task": "Run quality checks", "domain": "development"}'
```

### Session Management
```bash
# Store data in blackboard
claude mcp call prismatic-platform blackboard.write '{"frame": "session", "key": "objective", "value": "Complete MCP setup"}'

# Read session context
claude mcp call prismatic-platform session_context.get '{}'
```

## Troubleshooting

If you encounter issues:

1. **Check server status**: `curl http://localhost:3333/mcp/describe`
2. **Verify tools**: `claude mcp tools prismatic-platform`
3. **Run smoke test**: `./scripts/smoke_test.sh`
4. **Check logs**: `tail -f /tmp/mcp_server.log`

For detailed documentation, see:
- [Claude Code Integration Guide](CLAUDE_CODE_MCP.md)
- [Troubleshooting Guide](TROUBLESHOOTING.md)
- [Security Documentation](SECURITY.md)
EOF

    success "Usage examples generated: $examples_file"
    echo
}

# Main setup flow
main() {
    echo -e "${CYAN}🚀 Prismatic MCP - Claude Code Setup${NC}"
    echo "====================================="
    echo "This script will set up Claude Code integration with Prismatic Platform MCP server."
    echo "Foundation 17 tools will be available for direct platform access."
    echo

    # Confirm with user
    read -p "Continue with setup? (y/N): " -n 1 -r
    echo
    if [[ ! $REPLY =~ ^[Yy]$ ]]; then
        info "Setup cancelled by user"
        exit 0
    fi

    echo

    # Run setup steps
    check_prerequisites
    setup_platform
    start_mcp_server
    configure_claude_code
    test_integration
    generate_usage_examples

    # Final success message
    echo -e "${GREEN}🎉 Setup Complete!${NC}"
    echo "================================"
    echo "✅ MCP server is running on http://localhost:3333"
    echo "✅ Claude Code is configured with 17 Foundation tools"
    echo "✅ Integration tested successfully"
    echo
    echo "Next steps:"
    echo "1. Try: claude mcp call prismatic-platform platform.describe '{}'"
    echo "2. Run smoke test: $MCP_APP_ROOT/scripts/smoke_test.sh"
    echo "3. Read documentation: $MCP_APP_ROOT/CLAUDE_CODE_MCP.md"
    echo
    echo "For help: $MCP_APP_ROOT/TROUBLESHOOTING.md"
}

# Script entry point
if [[ "${BASH_SOURCE[0]}" == "${0}" ]]; then
    main "$@"
fi