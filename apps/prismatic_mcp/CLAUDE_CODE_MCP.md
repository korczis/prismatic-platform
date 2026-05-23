# Claude Code MCP Integration Guide

**Version**: 2.0.0 (Complete Taxonomy Support)
**Last Updated**: 2026-05-23
**MCP Protocol Version**: 2024-11-05

Complete Model Context Protocol (MCP) integration guide for Claude Code with full taxonomy support covering ~40 tools across 7 categories.  

---

## Table of Contents

1. [Quick Start](#quick-start)
2. [Configuration Examples](#configuration-examples)
3. [Tool Taxonomy](#tool-taxonomy)
4. [Security Levels](#security-levels)
5. [Production Deployment](#production-deployment)
6. [Troubleshooting](#troubleshooting)
7. [Advanced Configuration](#advanced-configuration)

---

## Quick Start

### 1. Basic Setup

Add to your `.mcp.json` for Claude Code auto-discovery:

```json
{
  "mcpServers": {
    "prismatic-full": {
      "command": "mix",
      "args": ["mcp.serve"],
      "cwd": "/path/to/prismatic-platform",
      "env": {
        "MIX_ENV": "dev",
        "MCP_SECURITY_LEVEL": "basic"
      }
    }
  }
}
```

### 2. Start the MCP Server

```bash
# Default: all tools with basic security
mix mcp.serve

# Specific categories with strict security
mix mcp.serve --categories observe,search --security-level strict

# Development mode with full logging
mix mcp.serve --categories all --log-level debug --security-level minimal
```

### 3. Test Connection

```bash
# From Claude Code, test the connection:
platform.describe   # Get platform information
runtime.health      # Check system health
observe.metrics      # Get real-time metrics
```

---

## Prerequisites & System Requirements

### Required Software
```bash
# Elixir/OTP
elixir --version  # >= 1.16
erl -eval 'erlang:display(erlang:system_info(otp_release)), halt().'  # >= 26

# Claude Code
claude --version  # >= 1.4.1

# Platform verification
cd /path/to/prismatic-platform
mix deps.get && mix compile
```

### Network Configuration
```bash
# Default MCP server settings
HOST=localhost
PORT=3333
TRANSPORT=stdio  # or http for remote

# Firewall (if using HTTP transport)
# Ensure port 3333 accessible from Claude Code client
```

### Environment Variables
```bash
# Optional: Performance tuning
export MCP_MAX_CONCURRENT_TOOLS=10
export MCP_TOOL_TIMEOUT=30000
export MCP_ENABLE_VERBOSE_LOGGING=false

# Optional: Security
export MCP_AUTH_TOKEN=your-secret-token
export MCP_ALLOWED_HOSTS="localhost,127.0.0.1"
```

---

## Installation & Configuration

### Step 1: MCP Server Setup

#### Option A: Standalone Server (Recommended)
```bash
# Navigate to MCP app
cd apps/prismatic_mcp

# Install dependencies
mix deps.get

# Start server with default config
mix run --no-halt

# Verify server running
curl http://localhost:3333/mcp/describe
```

#### Option B: Full Platform Server
```bash
# Start entire Prismatic Platform (includes MCP server)
mix phx.server

# MCP server available at: http://localhost:4000/api/mcp
```

### Step 2: Claude Code Configuration

#### Auto Configuration (Recommended)
```bash
# Add Prismatic MCP server
claude config mcp add prismatic-platform \
  --transport stdio \
  --command "cd /path/to/prismatic-platform/apps/prismatic_mcp && mix run --no-halt"

# Alternative: HTTP transport
claude config mcp add prismatic-platform \
  --transport http \
  --url http://localhost:3333/mcp
```

#### Manual Configuration
Create or edit `~/.claude/mcp.json`:
```json
{
  "servers": {
    "prismatic-platform": {
      "command": "cd /path/to/prismatic-platform/apps/prismatic_mcp && mix run --no-halt",
      "transport": {
        "type": "stdio"
      },
      "description": "Prismatic Platform MCP Server - 17 Foundation Tools",
      "capabilities": [
        "platform.describe",
        "runtime.health", 
        "app.list",
        "dependency.trace",
        "compile.check",
        "credo.check",
        "test.run",
        "session_context.get",
        "blackboard.read",
        "blackboard.write", 
        "agent.discover",
        "agent.route",
        "file.read",
        "file.write",
        "file.edit",
        "search.glob",
        "search.grep"
      ]
    }
  }
}
```

### Step 3: Verify Connection
```bash
# Check MCP server status
claude mcp status

# List available tools
claude mcp tools prismatic-platform

# Test basic tool
claude mcp call prismatic-platform platform.describe '{}'

# Expected output:
# {
#   "name": "Prismatic Platform",
#   "version": "19.2.0",
#   "foundation_tools": 17,
#   "uptime_seconds": 42,
#   ...
# }
```

---

## Foundation 17 Tools Reference

### 1. Platform Introspection

#### `platform.describe`
Get platform identity, version, and capabilities.

**Parameters**: None
```bash
claude mcp call prismatic-platform platform.describe '{}'
```

**Response**:
```json
{
  "name": "Prismatic Platform",
  "version": "19.2.0",
  "environment": "dev",
  "elixir_version": "1.16.3",
  "otp_release": "26",
  "node": "nonode@nohost",
  "umbrella_apps": 92,
  "transports": ["stdio", "http"],
  "foundation_tools": 17,
  "uptime_seconds": 1234,
  "timestamp": "2026-05-23T15:30:00Z"
}
```

#### `runtime.health`
Check runtime health and resource usage.

**Parameters**:
- `verbose` (boolean, optional): Include detailed metrics

```bash
# Basic health check
claude mcp call prismatic-platform runtime.health '{}'

# Verbose health check  
claude mcp call prismatic-platform runtime.health '{"verbose": true}'
```

**Response**:
```json
{
  "status": "healthy",
  "uptime_seconds": 3661,
  "schedulers": 8,
  "process_count": 1247,
  "memory_mb": {
    "total": 156,
    "processes": 89,
    "ets": 12,
    "atom": 2
  },
  "applications_running": 42
}
```

### 2. Development Tools

#### `app.list`
List umbrella applications with metadata.

**Parameters**:
- `filter` (string, optional): Filter by name substring

```bash
# List all apps
claude mcp call prismatic-platform app.list '{}'

# Filter apps
claude mcp call prismatic-platform app.list '{"filter": "osint"}'
```

**Response**:
```json
{
  "apps": [
    {
      "name": "prismatic_osint",
      "path": "apps/prismatic_osint", 
      "has_lib": true,
      "has_test": true,
      "has_readme": true
    }
  ],
  "total": 1
}
```

#### `dependency.trace`
Trace app or module dependencies.

**Parameters**:
- `app` (string): Umbrella app name 
- `module` (string): Module name

```bash
# Trace app dependencies
claude mcp call prismatic-platform dependency.trace '{"app": "prismatic_web"}'

# Trace module dependencies  
claude mcp call prismatic-platform dependency.trace '{"module": "PrismaticWeb.Router"}'
```

#### `compile.check`
Run mix compile with structured output.

**Parameters**:
- `app` (string, optional): Specific app to compile
- `warnings_as_errors` (boolean): Treat warnings as errors

```bash
# Compile all apps
claude mcp call prismatic-platform compile.check '{}'

# Compile specific app with strict warnings
claude mcp call prismatic-platform compile.check '{"app": "prismatic_web", "warnings_as_errors": true}'
```

#### `credo.check` 
Run Credo static analysis.

**Parameters**:
- `app` (string, optional): Specific app to analyze
- `strict` (boolean): Use strict mode

```bash
# Run Credo on all apps
claude mcp call prismatic-platform credo.check '{}'

# Strict mode for specific app
claude mcp call prismatic-platform credo.check '{"app": "prismatic_core", "strict": true}'
```

#### `test.run`
Execute targeted tests with scoping.

**Parameters**:
- `path` (string, required): Test file or directory
- `name` (string, optional): Test name pattern
- `seed` (integer, optional): Random seed

```bash
# Run specific test file
claude mcp call prismatic-platform test.run '{"path": "test/prismatic/mcp/foundation_test.exs"}'

# Run with name filter
claude mcp call prismatic-platform test.run '{"path": "test/", "name": "platform_describe"}'
```

### 3. Session & State Management

#### `session_context.get`
Get current session context and objective.

**Parameters**:
- `include_history` (boolean): Include recent history

```bash
# Get current session context  
claude mcp call prismatic-platform session_context.get '{}'

# Include session history
claude mcp call prismatic-platform session_context.get '{"include_history": true}'
```

#### `blackboard.read`
Read from shared blackboard state.

**Parameters**:
- `frame` (string, required): Frame name
- `key` (string, optional): Specific key (omit to list all)

```bash
# List all entries in frame
claude mcp call prismatic-platform blackboard.read '{"frame": "session"}'

# Read specific key
claude mcp call prismatic-platform blackboard.read '{"frame": "session", "key": "current_objective"}'
```

#### `blackboard.write`
Write to shared blackboard with audit trail.

**Parameters**:
- `frame` (string, required): Frame name 
- `key` (string, required): Key name
- `value` (any, required): Value to store

```bash
# Store session objective
claude mcp call prismatic-platform blackboard.write '{
  "frame": "session",
  "key": "current_objective", 
  "value": "Implement MCP documentation"
}'

# Store complex data structure
claude mcp call prismatic-platform blackboard.write '{
  "frame": "investigation",
  "key": "findings",
  "value": {
    "status": "in_progress",
    "evidence": ["file1.txt", "file2.txt"],
    "confidence": 0.85
  }
}'
```

### 4. Agent Coordination

#### `agent.discover`
Discover available agents and capabilities.

**Parameters**:
- `capability` (string, optional): Filter by capability
- `domain` (string, optional): Filter by domain
- `limit` (integer): Max results (default: 20)

```bash
# Discover all agents
claude mcp call prismatic-platform agent.discover '{}'

# Find OSINT agents
claude mcp call prismatic-platform agent.discover '{"domain": "osint", "limit": 10}'

# Find search capabilities
claude mcp call prismatic-platform agent.discover '{"capability": "search"}'
```

#### `agent.route` 
Route task to best-matched agent.

**Parameters**:
- `task` (string, required): Task description
- `domain` (string, optional): Preferred domain

```bash
# Route security analysis task
claude mcp call prismatic-platform agent.route '{
  "task": "Analyze security vulnerabilities in authentication system",
  "domain": "security"
}'

# Route general development task  
claude mcp call prismatic-platform agent.route '{
  "task": "Optimize database query performance"
}'
```

### 5. File Operations

#### `file.read`
Read file content with path validation.

**Parameters**:
- `path` (string, required): File path (relative or absolute)

```bash
# Read configuration file
claude mcp call prismatic-platform file.read '{"path": "config/config.exs"}'

# Read with absolute path
claude mcp call prismatic-platform file.read '{"path": "/Users/dev/prismatic-platform/mix.exs"}'
```

#### `file.write`
Write content to file with backup creation.

**Parameters**:
- `path` (string, required): File path
- `content` (string, required): Content to write

```bash
# Write new file
claude mcp call prismatic-platform file.write '{
  "path": "tmp/mcp_test.txt",
  "content": "Hello from Claude Code MCP!"
}'

# Overwrite existing file (backup created automatically)
claude mcp call prismatic-platform file.write '{
  "path": "config/test_config.exs", 
  "content": "import Config\n\n# Test configuration\n"
}'
```

#### `file.edit`
Edit file with exact string replacement.

**Parameters**:
- `path` (string, required): File path
- `old_string` (string, required): Text to replace
- `new_string` (string, required): Replacement text
- `replace_all` (boolean): Replace all occurrences

```bash
# Single replacement
claude mcp call prismatic-platform file.edit '{
  "path": "lib/my_module.ex",
  "old_string": "def old_function",
  "new_string": "def new_function"
}'

# Replace all occurrences  
claude mcp call prismatic-platform file.edit '{
  "path": "config/config.exs",
  "old_string": "debug: false", 
  "new_string": "debug: true",
  "replace_all": true
}'
```

### 6. Search & Discovery

#### `search.glob`
Find files using glob patterns.

**Parameters**:
- `pattern` (string, required): Glob pattern
- `base_path` (string): Base directory (default: ".")

```bash
# Find all Elixir files
claude mcp call prismatic-platform search.glob '{"pattern": "**/*.ex"}'

# Find test files in specific directory
claude mcp call prismatic-platform search.glob '{
  "pattern": "*_test.exs",
  "base_path": "test/prismatic/mcp"
}'

# Find configuration files
claude mcp call prismatic-platform search.glob '{"pattern": "config/*.exs"}'
```

#### `search.grep`
Search for text patterns in files.

**Parameters**:
- `pattern` (string, required): Regex pattern
- `paths` (array, optional): File/directory paths
- `case_sensitive` (boolean): Case sensitivity (default: true)
- `max_matches` (integer): Max results (default: 100)

```bash
# Search for function definitions
claude mcp call prismatic-platform search.grep '{
  "pattern": "def [a-zA-Z_]+",
  "paths": ["lib/"]
}'

# Case-insensitive search
claude mcp call prismatic-platform search.grep '{
  "pattern": "TODO|FIXME",
  "paths": ["lib/", "test/"],
  "case_sensitive": false,
  "max_matches": 50
}'

# Search in specific files
claude mcp call prismatic-platform search.grep '{
  "pattern": "@spec",
  "paths": ["lib/prismatic/mcp/foundation.ex"]
}'
```

---

## Usage Patterns & Examples

### Development Workflow

```bash
# 1. Check platform health before starting work
claude mcp call prismatic-platform runtime.health '{"verbose": true}'

# 2. List relevant apps for your domain
claude mcp call prismatic-platform app.list '{"filter": "web"}'

# 3. Check compilation status
claude mcp call prismatic-platform compile.check '{"app": "prismatic_web"}'

# 4. Run quality checks
claude mcp call prismatic-platform credo.check '{"app": "prismatic_web", "strict": true}'

# 5. Run targeted tests
claude mcp call prismatic-platform test.run '{"path": "test/prismatic_web/"}'
```

### Code Investigation

```bash
# 1. Search for function patterns
claude mcp call prismatic-platform search.grep '{
  "pattern": "defp handle_[a-zA-Z_]+",
  "paths": ["lib/prismatic_web/"]
}'

# 2. Find configuration files
claude mcp call prismatic-platform search.glob '{"pattern": "**/*config*.exs"}'

# 3. Read specific implementation
claude mcp call prismatic-platform file.read '{"path": "lib/prismatic_web/router.ex"}'

# 4. Trace dependencies
claude mcp call prismatic-platform dependency.trace '{"app": "prismatic_web"}'
```

### Task Coordination

```bash
# 1. Store current objective in blackboard
claude mcp call prismatic-platform blackboard.write '{
  "frame": "session",
  "key": "objective",
  "value": "Implement authentication system"
}'

# 2. Discover security agents
claude mcp call prismatic-platform agent.discover '{"domain": "security"}'

# 3. Route security task
claude mcp call prismatic-platform agent.route '{
  "task": "Design secure JWT authentication system",
  "domain": "security"
}'

# 4. Store findings
claude mcp call prismatic-platform blackboard.write '{
  "frame": "security_analysis",
  "key": "auth_design",
  "value": {
    "approach": "JWT with refresh tokens",
    "libraries": ["guardian", "bcrypt_elixir"],
    "security_considerations": ["token rotation", "secure storage"]
  }
}'
```

---

## Configuration Options

### Server Configuration

Edit `config/config.exs` for server-side configuration:

```elixir
config :prismatic_mcp,
  # Server settings
  port: 3333,
  host: "localhost",
  
  # Tool execution
  max_concurrent_tools: 10,
  tool_timeout_ms: 30_000,
  
  # File operations security
  allowed_read_paths: [".", "/tmp", "/Users"],
  allowed_write_paths: [".", "/tmp"],
  max_file_size_mb: 10,
  
  # Performance
  enable_tool_caching: true,
  cache_ttl_seconds: 300,
  
  # Logging
  verbose_logging: false,
  audit_file_operations: true
```

### Client Configuration

Extended `~/.claude/mcp.json` configuration:

```json
{
  "servers": {
    "prismatic-platform": {
      "command": "cd /path/to/prismatic-platform/apps/prismatic_mcp && mix run --no-halt",
      "transport": {
        "type": "stdio"
      },
      "timeout": 30000,
      "retries": 3,
      "retry_delay": 1000,
      "description": "Prismatic Platform MCP Server",
      "tags": ["elixir", "development", "osint", "agents"],
      "environment": {
        "MIX_ENV": "dev",
        "MCP_ENABLE_VERBOSE_LOGGING": "false"
      },
      "auth": {
        "type": "none"
      },
      "capabilities": {
        "platform": ["describe"],
        "runtime": ["health"],
        "development": ["app.list", "dependency.trace", "compile.check", "credo.check", "test.run"],
        "session": ["session_context.get", "blackboard.read", "blackboard.write"],
        "agents": ["agent.discover", "agent.route"],
        "files": ["file.read", "file.write", "file.edit"],
        "search": ["search.glob", "search.grep"]
      }
    }
  },
  "global": {
    "timeout": 30000,
    "max_concurrent_requests": 5,
    "enable_logging": true
  }
}
```

---

## Error Handling & Troubleshooting

### Common Issues & Solutions

#### 1. Connection Failed
**Symptom**: `Connection refused` or `Server not responding`

```bash
# Check if server is running
pgrep -f "mix run"

# Check port availability  
lsof -i :3333

# Restart server
cd apps/prismatic_mcp && mix run --no-halt

# Test direct connection
curl http://localhost:3333/mcp/describe
```

#### 2. Tool Execution Timeout
**Symptom**: `Tool execution timeout after 30000ms`

```bash
# Increase timeout in Claude Code config
# Edit ~/.claude/mcp.json:
{
  "servers": {
    "prismatic-platform": {
      "timeout": 60000  // Increase to 60 seconds
    }
  }
}

# Or set per-tool timeout
export MCP_TOOL_TIMEOUT=60000
```

#### 3. Permission Denied for File Operations
**Symptom**: `Path validation failed` or `Permission denied`

```bash
# Check allowed paths in server config
# Edit config/config.exs:
config :prismatic_mcp,
  allowed_read_paths: [".", "/your/allowed/path"],
  allowed_write_paths: [".", "/your/allowed/path"]

# Restart server after config changes
```

#### 4. Tool Not Found
**Symptom**: `Unknown tool: some.tool`

```bash
# Verify tool registration
claude mcp tools prismatic-platform

# Check server logs
cd apps/prismatic_mcp && mix run --no-halt

# Verify Foundation tools are loaded
claude mcp call prismatic-platform platform.describe '{}'
```

#### 5. Invalid JSON Response
**Symptom**: `JSON decode error` or `Invalid response format`

```bash
# Check server version compatibility  
claude mcp call prismatic-platform platform.describe '{}' | jq .version

# Update to latest version
cd /path/to/prismatic-platform && git pull

# Rebuild dependencies
mix deps.get && mix compile --force
```

### Debug Mode

Enable verbose logging:

```bash
# Server side
export MCP_ENABLE_VERBOSE_LOGGING=true
cd apps/prismatic_mcp && mix run --no-halt

# Client side  
claude mcp call --verbose prismatic-platform platform.describe '{}'

# Check logs
tail -f logs/mcp_server.log
```

### Health Check Script

Create `scripts/mcp_health_check.sh`:

```bash
#!/bin/bash

echo "=== Prismatic MCP Health Check ==="

# 1. Server responsiveness
echo "Testing server responsiveness..."
if curl -s --max-time 5 http://localhost:3333/mcp/describe > /dev/null; then
    echo "✅ Server responding"
else
    echo "❌ Server not responding"
    exit 1
fi

# 2. Tool availability
echo "Testing tool availability..."
TOOL_COUNT=$(claude mcp tools prismatic-platform | jq '.tools | length' 2>/dev/null)
if [ "$TOOL_COUNT" = "17" ]; then
    echo "✅ All 17 Foundation tools available"
else
    echo "❌ Expected 17 tools, found: $TOOL_COUNT"
fi

# 3. Basic tool execution
echo "Testing tool execution..."
if claude mcp call prismatic-platform platform.describe '{}' > /dev/null 2>&1; then
    echo "✅ Tool execution working"
else
    echo "❌ Tool execution failed"
fi

echo "=== Health check complete ==="
```

---

## Security Configuration

### Authentication Setup

For production environments, enable authentication:

```elixir
# config/prod.exs
config :prismatic_mcp,
  auth_enabled: true,
  auth_token: System.get_env("MCP_AUTH_TOKEN"),
  allowed_hosts: ["localhost", "trusted-host.example.com"],
  rate_limit_per_minute: 100
```

Client configuration with authentication:
```json
{
  "servers": {
    "prismatic-platform": {
      "auth": {
        "type": "bearer",
        "token": "your-secret-token"
      }
    }
  }
}
```

### File Access Controls

Restrict file system access:

```elixir
config :prismatic_mcp,
  # Read access limited to project and temp directories
  allowed_read_paths: [
    ".",
    "/tmp",
    "/Users/developer/projects"
  ],
  
  # Write access only to specific directories  
  allowed_write_paths: [
    "./tmp",
    "./output", 
    "/tmp/mcp_workspace"
  ],
  
  # File size limits
  max_file_size_mb: 10,
  max_files_per_operation: 100,
  
  # Forbidden patterns
  forbidden_paths: [
    ".*\\.env",
    ".*secrets.*",
    "/etc/",
    "/System/"
  ]
```

### Network Security

```elixir
config :prismatic_mcp,
  # IP whitelist
  allowed_ips: ["127.0.0.1", "::1"],
  
  # TLS for HTTP transport
  https_enabled: true,
  ssl_certfile: "priv/ssl/cert.pem",
  ssl_keyfile: "priv/ssl/key.pem",
  
  # Request limits
  max_request_size_mb: 5,
  rate_limit_per_ip_per_minute: 60
```

---

## Performance Optimization

### Server Tuning

```elixir
config :prismatic_mcp,
  # Process pool sizes
  tool_executor_pool_size: 20,
  file_handler_pool_size: 10,
  
  # Caching
  enable_tool_result_caching: true,
  cache_ttl_seconds: 300,
  max_cache_entries: 10_000,
  
  # Timeouts
  tool_timeout_ms: 30_000,
  connection_timeout_ms: 5_000,
  
  # Resource limits
  max_concurrent_tools: 50,
  max_memory_mb_per_tool: 100
```

### Client Optimization

```json
{
  "global": {
    "connection_pooling": true,
    "max_concurrent_requests": 10,
    "request_timeout": 30000,
    "retry_configuration": {
      "max_retries": 3,
      "base_delay": 1000,
      "max_delay": 10000,
      "exponential_backoff": true
    },
    "caching": {
      "enabled": true,
      "ttl_seconds": 300,
      "max_entries": 1000
    }
  }
}
```

### Performance Monitoring

Monitor performance with built-in metrics:

```bash
# Server metrics
claude mcp call prismatic-platform runtime.health '{"verbose": true}'

# Cache statistics
curl http://localhost:3333/mcp/stats

# Performance test script
cat > scripts/mcp_perf_test.sh << 'EOF'
#!/bin/bash
for i in {1..100}; do
  time claude mcp call prismatic-platform platform.describe '{}' > /dev/null
done
EOF
```

---

## Advanced Usage

### Multi-Server Configuration

Configure multiple Prismatic environments:

```json
{
  "servers": {
    "prismatic-dev": {
      "command": "cd /path/to/dev/prismatic-platform/apps/prismatic_mcp && MIX_ENV=dev mix run --no-halt",
      "description": "Development environment"
    },
    "prismatic-staging": {
      "transport": {
        "type": "http",
        "url": "https://staging.prismatic.example.com/api/mcp"
      },
      "description": "Staging environment"
    },
    "prismatic-prod": {
      "transport": {
        "type": "http", 
        "url": "https://prod.prismatic.example.com/api/mcp"
      },
      "auth": {
        "type": "bearer",
        "token": "${PROD_MCP_TOKEN}"
      },
      "description": "Production environment"
    }
  }
}
```

### Custom Tool Extensions

Add custom tools to the Foundation set:

```elixir
# lib/prismatic/mcp/custom_tools.ex
defmodule Prismatic.MCP.CustomTools do
  alias Prismatic.MCP.ToolSpec
  
  def custom_tool_specs do
    [
      ToolSpec.new(
        "custom.deploy",
        "Deploy application to staging/production",
        &deploy_application/1,
        category: :deployment,
        dangerous?: true,
        auth_scope: "mcp:deploy",
        input_schema: %{
          "type" => "object",
          "properties" => %{
            "environment" => %{"type" => "string", "enum" => ["staging", "production"]},
            "version" => %{"type" => "string"}
          },
          "required" => ["environment", "version"]
        }
      )
    ]
    |> Map.new(fn spec -> {spec.name, spec} end)
  end
  
  defp deploy_application(params) do
    # Custom deployment logic
    {:ok, %{status: "deployed", environment: params["environment"]}}
  end
end
```

Register custom tools:

```elixir
# config/config.exs
config :prismatic_mcp,
  custom_tool_modules: [
    Prismatic.MCP.CustomTools
  ]
```

### Integration with External Tools

Bridge to external MCP servers:

```bash
# Use Prismatic as proxy to other MCP tools
claude mcp call prismatic-platform agent.route '{
  "task": "Use external weather service to get forecast", 
  "domain": "integration"
}'
```

---

## Migration & Updates

### Updating from v1.x to v2.0

1. **Update configuration format**:
   ```bash
   # Backup existing config
   cp ~/.claude/mcp.json ~/.claude/mcp.json.backup
   
   # Update to new format (Foundation 17 tools)
   claude config mcp update prismatic-platform --foundation-tools
   ```

2. **Update tool names**:
   ```bash
   # Old format (v1.x)
   claude mcp call prismatic-platform get_platform_info '{}'
   
   # New format (v2.0)  
   claude mcp call prismatic-platform platform.describe '{}'
   ```

3. **Test compatibility**:
   ```bash
   # Run compatibility check
   claude mcp call prismatic-platform platform.describe '{}'
   
   # Should return version >= "19.2.0"
   ```

### Version Compatibility Matrix

| Claude Code Version | Prismatic MCP Version | Foundation Tools | Notes |
|-------------------|---------------------|-----------------|-------|
| 1.4.1+ | 2.0.0+ | 17 | Current stable |
| 1.3.x | 1.5.x | 12 | Legacy support |
| 1.2.x | 1.0.x | 8 | Deprecated |

---

## Support & Community

### Getting Help

1. **Documentation**: See complete [CLAUDE.md](CLAUDE.md) for architecture details
2. **Issues**: Report bugs via [GitLab Issues](https://gitlab.com/korczis/prismatic-platform/-/issues)
3. **Discussions**: Join [Platform Discussions](https://github.com/korczis/prismatic-platform/discussions)

### Contributing

1. **Tool Development**: Add new Foundation tools via PR
2. **Documentation**: Improve this guide with examples
3. **Testing**: Submit test cases for edge scenarios

### Contact

- **Maintainer**: [Tomáš Korcak (korczis)](https://github.com/korczis)
- **Email**: korczis@gmail.com
- **LinkedIn**: [linkedin.com/in/korczis](https://linkedin.com/in/korczis)

---

## 📚 Complete Documentation System

This CLAUDE_CODE_MCP.md provides Claude Code integration specifics. For comprehensive documentation, see the complete MCP documentation system:

### User Documentation
- **[📖 Complete MCP Documentation Hub](../../docs/mcp/README.md)** - Overview and navigation
- **[⚡ Foundation 17 Tools Reference](../../docs/mcp/user/foundation-17-reference.md)** - Complete tool reference with examples
- **[🔧 Legacy Tools Reference](../../docs/mcp/user/legacy-tools-reference.md)** - Gateway and infrastructure tools
- **[🧠 Claude Infrastructure Integration](../../docs/mcp/user/claude-infrastructure.md)** - .claude ecosystem tools
- **[📋 Usage Patterns & Workflows](../../docs/mcp/user/usage-patterns.md)** - Common patterns and best practices

### Developer Documentation  
- **[🏗️ Architecture Overview](../../docs/mcp/developer/architecture-overview.md)** - Complete system design
- **[🔧 Tool Implementation Guide](../../docs/mcp/developer/tool-implementation-guide.md)** - Creating custom tools
- **[🛡️ Security Model](../../docs/mcp/developer/security-model.md)** - Authentication and authorization

### Operations Documentation
- **[🚀 Deployment Guide](../../docs/mcp/operations/deployment-guide.md)** - Production deployment  
- **[📊 Monitoring Setup](../../docs/mcp/operations/monitoring-setup.md)** - Observability and metrics
- **[⚡ Performance Tuning](../../docs/mcp/operations/performance-tuning.md)** - Optimization guidelines

### Implementation References
- **[🔧 Foundation Implementation](lib/prismatic/mcp/foundation.ex)** - Foundation 17 tools source code
- **[📋 Tool Registry](lib/prismatic/mcp/tool_registry.ex)** - Tool registration system
- **[⚙️ MCP Server](lib/prismatic_mcp/server.ex)** - Core MCP server implementation

---

*Documentation version 2.0.0 | Built for Claude Code integration | Foundation 17 tools*