# Prismatic Platform MCP Extension for Zed

**Direct HTTP integration with Prismatic Platform's comprehensive MCP server - no proxy layer needed!**

This extension provides native Zed integration with the Prismatic Platform's OpenAPI/Swagger-powered Model Context Protocol (MCP) server, enabling intelligent code analysis, testing, diagnostics, and coordination with 192 specialized agents.

## Overview

The Prismatic MCP Extension leverages the existing production MCP infrastructure directly through HTTP calls, maximizing utility while minimizing complexity. It provides access to 18 production endpoints, 192 specialized agents, and comprehensive platform diagnostics.

## Architecture

```
Zed Agent <-> Rust Extension <-> Direct HTTP <-> Prismatic MCP Server
     |             |                  |               |
   Agent Panel   WebAssembly      cURL/HTTP       Phoenix/Elixir
                                                   OpenAPI/Swagger
```

**Key Benefits:**
- ✅ **Zero Proxy Overhead** - Direct HTTP communication
- ✅ **Full OpenAPI Integration** - Leverages existing Swagger documentation
- ✅ **18 Production Endpoints** - Complete MCP API access
- ✅ **192 Specialized Agents** - Direct agent invocation
- ✅ **Real-time Diagnostics** - Live platform monitoring
- ✅ **Multi-instance Coordination** - Blackboard operations
- ✅ **Native Performance** - WebAssembly-compiled Rust extension

## Prerequisites

- **Zed Editor**: Version 0.157.0 or later with MCP support
- **Prismatic Platform**: Running locally on port 4000
- **Rust**: For building the extension (auto-installed by setup script)

## Installation

### Quick Install

```bash
cd prismatic-platform/.zed/extensions/prismatic-mcp
./install.sh
```

### Manual Installation

```bash
# 1. Build the extension
cargo build --release --target wasm32-wasi

# 2. Install in Zed
# Open Zed -> Extensions -> Install Dev Extension
# Select: .zed/extensions/prismatic-mcp/
```

### Development Installation

```bash
# Install as dev extension in Zed
# Cmd+Shift+P -> "zed: install dev extension"
# Select: .zed/extensions/prismatic-mcp/
```

## Configuration

### Environment Variables

```bash
# Required: Prismatic Platform MCP API URL
export PRISMATIC_MCP_URL="http://localhost:4000/api/mcp"

# Optional: Authentication token
export PRISMATIC_MCP_TOKEN="your-auth-token"

# Optional: Request timeout (default: 30 seconds)
export PRISMATIC_MCP_TIMEOUT="30"

# Optional: Enable debug logging
export PRISMATIC_MCP_DEBUG="true"
```

### Zed Settings

Add to your `~/.config/zed/settings.json`:

```json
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
    "context_servers": ["prismatic-mcp"]
  }
}
```

## Features & Usage

### 1. Agent Panel Integration

Open Zed's Agent Panel (`Cmd+Shift+A` or `Ctrl+Shift+A`) and interact with the AI agent:

```
"Analyze the code quality of this project"
"Run tests for the current file and show coverage"
"Execute Credo static analysis"
"Generate API documentation for all routes"
"Check compilation warnings across all environments"
"Coordinate with other development instances"
```

### 2. Available MCP Tools

#### Code Quality & Diagnostics
- **`compile_scan`** - Compilation analysis across dev/test/prod
- **`credo_scan`** - Static analysis with Credo
- **`quality_gates`** - Comprehensive quality checks
- **`tests_run`** - Test execution and coverage analysis

#### Route Management  
- **`routes_snapshot`** - Generate complete API documentation
- **`routes_coverage`** - Analyze route test coverage
- **`routes_scaffold`** - Scaffold new API routes

#### Agent Coordination
- **`agent_invoke`** - Delegate tasks to 192 specialized agents
- **`agent_list`** - Browse available agents and capabilities
- **`agent_get`** - Get detailed agent metadata

#### Multi-instance Coordination
- **`blackboard_put`** - Store coordination messages
- **`blackboard_get`** - Retrieve shared data
- **`blackboard_query`** - Query with filters and priorities

#### System Intelligence
- **`system_describe`** - Complete platform manifest
- **`system_state`** - Real-time system metrics
- **`events_stream`** - Live event streaming

### 3. Context Servers

The extension provides multiple context servers for different use cases:

- **`prismatic-mcp`** - Main JSON-RPC server with full protocol support
- **`prismatic-tools`** - Direct tools registry access
- **`prismatic-agents`** - 192 specialized agents directory
- **`prismatic-diagnostics`** - Real-time system diagnostics

### 4. Real-time Capabilities

- **Live Diagnostics** - Real-time compilation and testing feedback
- **Multi-instance Coordination** - Blackboard-based team coordination
- **Event Streaming** - Server-sent events for live updates
- **Health Monitoring** - Continuous platform health checks

## MCP Endpoints

The extension provides direct access to all 18 production MCP endpoints:

| Endpoint | Method | Description |
|----------|--------|-------------|
| `/describe` | GET | System manifest and capabilities |
| `/state` | GET | Runtime state and metrics |
| `/tools` | GET | Available tools registry |
| `/exec` | POST | Execute tools with parameters |
| `/events` | GET | Server-sent events stream |
| `/jsonrpc` | POST | Full JSON-RPC 2.0 protocol |
| `/blackboard/put` | POST | Store coordination messages |
| `/blackboard/get` | GET | Retrieve shared data |
| `/blackboard/query` | POST | Query with filters |
| `/agent/invoke` | POST | Delegate to specialized agents |
| `/agent/list` | GET | List all 192 agents |
| `/agent/get/{type}` | GET | Get agent metadata |
| `/chat/post` | POST | UI chat integration |
| `/pub` | POST | Publish to topics |
| `/sub` | POST | Subscribe to topics |
| `/unsub` | POST | Unsubscribe from topics |
| `/resources` | GET | List available resources |
| `/handshake` | POST | Instance registration |

## Examples

### Code Quality Analysis

```
User: "Check the code quality of this Elixir project"

Agent Response:
✅ Running comprehensive quality analysis...

📊 Quality Results:
- Compilation: ✅ 0 warnings (dev/test/prod)  
- Credo: ⚠️ 3 minor style issues
- Tests: ✅ 2,847/2,847 passing (100%)
- Coverage: 🎯 94.2%
- Quality Score: 🏆 96/100

🔧 Recommendations:
- Fix 3 Credo style violations
- Add tests for edge cases in PrismaticStorage.migrate/3
- Consider breaking down large function in Router.handle_request/2
```

### Agent Coordination

```
User: "Find the best agent for database optimization tasks"

Agent Response:
🤖 Agent Recommendation:

**Database Optimization Specialist**
- Agent: `database-optimizer-supreme`  
- Capabilities: SQL analysis, index optimization, query planning
- Experience: 15,000+ optimization tasks
- Success Rate: 97.3%
- Specialties: PostgreSQL, distributed systems, performance tuning

🚀 Ready to invoke? Ask me to "delegate database optimization to the specialist"
```

### Multi-instance Coordination

```
User: "What are other development instances working on?"

Agent Response:
📡 Multi-instance Coordination Status:

**Active Instances:**
- `claude-code-1`: Working on MCP extension improvements
- `cursor-dev-2`: Implementing new OSINT sources  
- `zed-local-3`: Optimizing storage adapters

**Shared Tasks:**
- 🎯 Quality Score Improvement (Target: 100/100)
- 🔄 TODO Elimination (354 → 100 remaining)
- 🚀 Production Readiness (Q1 2026)

**Coordination Messages:**
- "MCP health checks implemented" (claude-code-1, 2 min ago)
- "New Czech courts integration ready" (cursor-dev-2, 5 min ago)
```

## Troubleshooting

### Common Issues

**Extension not appearing in Zed:**
- Ensure Zed version 0.157.0+ with MCP support
- Check extension was built for `wasm32-wasip1` target
- Verify `extension.toml` syntax

**Connection errors:**
```bash
# Check Prismatic Platform is running
curl http://localhost:4000/api/mcp/describe

# Test authentication
curl -H "Authorization: Bearer $PRISMATIC_MCP_TOKEN" \
     http://localhost:4000/api/mcp/tools

# Check network connectivity
ping localhost
```

**Request timeouts:**
```bash
# Increase timeout
export PRISMATIC_MCP_TIMEOUT="60"

# Check server load
curl http://localhost:4000/api/mcp/state | jq '.data.performance'
```

### Debug Mode

Enable detailed logging:

```bash
export PRISMATIC_MCP_DEBUG="true"
```

Check logs in Zed's developer console:
- `Cmd+Option+I` (macOS) or `Ctrl+Shift+I` (Linux/Windows)

### Health Checks

```bash
# 1. Platform health
curl http://localhost:4000/api/mcp/describe

# 2. Tools availability  
curl http://localhost:4000/api/mcp/tools

# 3. Agent registry
curl http://localhost:4000/api/mcp/agent/list

# 4. System state
curl http://localhost:4000/api/mcp/state
```

## Development

### Building the Extension

```bash
# Install WebAssembly target
rustup target add wasm32-wasip1

# Build for release
cargo build --release --target wasm32-wasip1

# Build with debug info
cargo build --target wasm32-wasip1
```

### Testing

```bash
# Run unit tests
cargo test

# Test with Prismatic Platform
cd ../../../
mix phx.server  # Start platform
cd .zed/extensions/prismatic-mcp
./test.sh      # Run integration tests
```

### Extension Structure

```
.zed/extensions/prismatic-mcp/
├── extension.toml          # Extension manifest with 4 context servers
├── Cargo.toml             # Rust dependencies (minimal)
├── src/
│   └── lib.rs             # Main extension (direct HTTP implementation)
├── examples/
│   └── tool_request.rs    # Usage examples
├── install.sh             # Automated installation
├── test.sh               # Integration tests
└── README.md             # This documentation
```

## Performance

- **Cold Start**: <100ms (no proxy initialization)
- **Request Latency**: Direct HTTP to Phoenix (no overhead)
- **Memory Usage**: <1MB WebAssembly module
- **Concurrent Requests**: Up to 4 (configurable)
- **Caching**: Leverages Prismatic's built-in response caching

## Security

- **Authentication**: Bearer token support
- **Rate Limiting**: Respects Prismatic's 120 req/min limit  
- **Audit Logging**: All executions logged by Prismatic
- **Permissions**: Uses Prismatic's RBAC system
- **Network**: Local-only by default (localhost:4000)

## Contributing

1. **Fork** the Prismatic Platform repository
2. **Create** feature branch: `git checkout -b feature/zed-mcp-enhancement`
3. **Implement** changes in `.zed/extensions/prismatic-mcp/`
4. **Test** with local Zed installation
5. **Submit** PR with detailed description

### Development Guidelines

- **Rust Code**: Follow `rustfmt` and `clippy` recommendations
- **Documentation**: Update README.md for new features
- **Testing**: Add unit tests for new functionality
- **Performance**: Keep WebAssembly module size minimal

## Roadmap

### Phase 1: Foundation (✅ Complete)
- Direct HTTP integration
- 18 MCP endpoints
- Basic authentication
- Agent panel integration

### Phase 2: Enhancement (🔄 In Progress)
- WebSocket support for real-time events
- Advanced tool parameter validation  
- Rich error reporting with suggestions
- Performance optimizations

### Phase 3: Advanced (📅 Planned)
- GraphQL endpoint support
- Custom tool definitions
- Multi-workspace coordination
- Advanced caching strategies

## License

This extension is part of the Prismatic Platform project and follows the same licensing terms.

## Support & Community

- **Issues**: [GitHub Issues](https://github.com/korczis/prismatic-platform/issues)
- **Documentation**: [Prismatic Platform Docs](https://prismatic.dev/docs)
- **API Reference**: [OpenAPI Docs](http://localhost:4000/api/docs)
- **Swagger UI**: [Interactive API](http://localhost:4000/swaggerui)
- **Community**: [Discord Server](https://discord.gg/prismatic)

---

**Experience the full power of Prismatic Platform directly in Zed Editor! 🚀**

*Built with precision for maximum developer productivity.*

**Last Updated**: 2025-11-12  
**Extension Version**: 1.0.0  
**Minimum Zed**: 0.157.0  
**Prismatic Platform**: Compatible with all versions

---

**CONFIDENTIAL AND PROPRIETARY**
*Property of Prismatic Platform. Unauthorized distribution prohibited.*

[GHL License](../../../docs/ghl/README.md)
