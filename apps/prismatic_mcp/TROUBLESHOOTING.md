# Prismatic MCP Troubleshooting Guide

**Version**: 2.0.0  
**Last Updated**: 2026-05-23  
**Target**: Claude Code 1.4.1+ with Prismatic Platform MCP Server  

---

## Quick Diagnostic Commands

```bash
# 1. Check MCP server status
curl -s http://localhost:3333/mcp/describe | jq .

# 2. Verify Claude Code MCP configuration  
cat ~/.claude/mcp.json | jq .servers

# 3. Test basic tool execution
claude mcp call prismatic-platform platform.describe '{}'

# 4. Check server process
pgrep -f "mix run" | head -1

# 5. Check port availability
lsof -i :3333
```

---

## Common Issues & Solutions

### 1. Connection Issues

#### 🔴 Issue: Connection Refused / Server Not Responding
**Symptoms**:
- `Connection refused` error
- `Server not responding` timeout
- Claude Code shows "Server unavailable"

**Diagnosis**:
```bash
# Check if server process is running
ps aux | grep "mix run"

# Check if port is available
lsof -i :3333

# Test direct server access
curl http://localhost:3333/mcp/describe
```

**Solutions**:
```bash
# Solution 1: Start the server
cd apps/prismatic_mcp
mix run --no-halt

# Solution 2: Check dependencies
mix deps.get && mix compile

# Solution 3: Use different port (if 3333 is occupied)
export MCP_PORT=3334
mix run --no-halt

# Solution 4: Full platform restart
cd /path/to/prismatic-platform
mix phx.server  # MCP available at :4000/api/mcp
```

#### 🔴 Issue: SSL/TLS Certificate Errors
**Symptoms**:
- `SSL certificate verification failed`
- `TLS handshake failed`

**Solutions**:
```bash
# For development: disable SSL verification
export MCP_VERIFY_SSL=false

# For production: fix certificate chain
openssl s_client -connect your-server.com:443 -showcerts

# Update Claude Code config to use HTTP instead of HTTPS
{
  "servers": {
    "prismatic-platform": {
      "transport": {
        "type": "http",
        "url": "http://localhost:3333/mcp"
      }
    }
  }
}
```

### 2. Authentication & Authorization

#### 🔴 Issue: Permission Denied for File Operations
**Symptoms**:
- `Path validation failed`
- `Permission denied`
- `Access to path not allowed`

**Diagnosis**:
```bash
# Check current working directory
pwd

# Check file permissions
ls -la path/to/file

# Test with absolute path
claude mcp call prismatic-platform file.read '{"path": "/full/path/to/file"}'
```

**Solutions**:
```bash
# Solution 1: Update server configuration
# Edit config/config.exs:
config :prismatic_mcp,
  allowed_read_paths: [
    ".",
    "/Users/yourusername/projects", 
    "/tmp"
  ],
  allowed_write_paths: [
    "./tmp",
    "./output",
    "/tmp/mcp_workspace"
  ]

# Solution 2: Use relative paths from project root
cd /path/to/prismatic-platform
claude mcp call prismatic-platform file.read '{"path": "mix.exs"}'

# Solution 3: Check file ownership
sudo chown -R $USER:$USER /path/to/files
```

#### 🔴 Issue: API Authentication Failed
**Symptoms**:
- `401 Unauthorized`
- `Invalid authentication token`

**Solutions**:
```bash
# Check if auth is enabled
grep -r "auth_enabled" config/

# Disable auth for development
# In config/dev.exs:
config :prismatic_mcp,
  auth_enabled: false

# Or set proper token
export MCP_AUTH_TOKEN="your-secret-token"

# Update Claude Code config
{
  "servers": {
    "prismatic-platform": {
      "auth": {
        "type": "bearer",
        "token": "${MCP_AUTH_TOKEN}"
      }
    }
  }
}
```

### 3. Tool Execution Issues

#### 🔴 Issue: Tool Execution Timeout
**Symptoms**:
- `Tool execution timeout after 30000ms`
- `Request timed out`
- Tool hangs without response

**Diagnosis**:
```bash
# Check server resource usage
claude mcp call prismatic-platform runtime.health '{"verbose": true}'

# Monitor server logs
tail -f logs/mcp_server.log

# Test with simpler tool
claude mcp call prismatic-platform platform.describe '{}'
```

**Solutions**:
```bash
# Solution 1: Increase timeout in Claude Code
# Edit ~/.claude/mcp.json:
{
  "servers": {
    "prismatic-platform": {
      "timeout": 60000  // 60 seconds
    }
  }
}

# Solution 2: Increase server-side timeout
export MCP_TOOL_TIMEOUT=60000
cd apps/prismatic_mcp && mix run --no-halt

# Solution 3: Optimize tool parameters
# Use smaller scope for large operations
claude mcp call prismatic-platform app.list '{"filter": "web"}'

# Solution 4: Check system resources
htop
df -h
```

#### 🔴 Issue: Tool Not Found
**Symptoms**:
- `Unknown tool: some.tool`
- `Tool not registered`

**Diagnosis**:
```bash
# List available tools
claude mcp tools prismatic-platform

# Check Foundation tools are loaded
claude mcp call prismatic-platform platform.describe '{}' | jq .foundation_tools

# Verify server version
curl http://localhost:3333/mcp/describe | jq .version
```

**Solutions**:
```bash
# Solution 1: Restart server to reload tools
cd apps/prismatic_mcp
mix run --no-halt

# Solution 2: Check for typos in tool name
# Correct: platform.describe
# Wrong: platform.describe_info

# Solution 3: Update to latest version
cd /path/to/prismatic-platform
git pull
mix deps.get && mix compile
```

#### 🔴 Issue: Invalid Tool Parameters
**Symptoms**:
- `Invalid parameters schema`
- `Required parameter missing`
- `Type validation failed`

**Solutions**:
```bash
# Check tool schema
claude mcp describe-tool prismatic-platform platform.describe

# Use proper JSON format
# ✅ Correct:
claude mcp call prismatic-platform file.read '{"path": "mix.exs"}'

# ❌ Wrong:
claude mcp call prismatic-platform file.read '{path: "mix.exs"}'

# Check required parameters
claude mcp call prismatic-platform test.run '{"path": "test/"}' # ✅ required
claude mcp call prismatic-platform test.run '{}' # ❌ missing path
```

### 4. Performance Issues

#### 🔴 Issue: Slow Tool Response Times
**Symptoms**:
- Tools taking >10 seconds to respond
- High CPU/memory usage
- System becomes unresponsive

**Diagnosis**:
```bash
# Check server health
claude mcp call prismatic-platform runtime.health '{"verbose": true}'

# Monitor resource usage
top -p $(pgrep -f "mix run")

# Check for large files/directories
du -sh apps/*/
```

**Solutions**:
```bash
# Solution 1: Optimize server configuration
# In config/config.exs:
config :prismatic_mcp,
  max_concurrent_tools: 5,  # Reduce from default 10
  tool_timeout_ms: 15_000,  # Reduce from 30s
  max_file_size_mb: 5       # Reduce from 10MB

# Solution 2: Use more specific tool parameters
# ✅ Efficient:
claude mcp call prismatic-platform search.glob '{"pattern": "*.ex", "base_path": "lib/"}'

# ❌ Inefficient:
claude mcp call prismatic-platform search.glob '{"pattern": "**/*.*"}'

# Solution 3: Clear cache if needed
rm -rf _build/dev/
mix deps.clean --all
mix compile
```

#### 🔴 Issue: Memory Leaks / High Memory Usage
**Diagnosis**:
```bash
# Check memory usage over time
while true; do
  echo "$(date): $(ps -o rss= -p $(pgrep -f "mix run") | awk '{print $1/1024 "MB"}')"
  sleep 30
done

# Check for ETS table growth
claude mcp call prismatic-platform runtime.health '{"verbose": true}' | jq .ets_table_count
```

**Solutions**:
```bash
# Restart server periodically
pkill -f "mix run"
cd apps/prismatic_mcp && mix run --no-halt

# Configure memory limits
export ERL_MAX_PORTS=65536
export ERL_MAX_ETS_TABLES=32768

# Monitor with better tools
mix observer
```

### 5. Configuration Issues

#### 🔴 Issue: Invalid Claude Code Configuration
**Symptoms**:
- `Configuration validation failed`
- `Invalid server configuration`

**Diagnosis**:
```bash
# Validate JSON syntax
cat ~/.claude/mcp.json | jq empty

# Check required fields
cat ~/.claude/mcp.json | jq .servers
```

**Solutions**:
```bash
# Use validated configuration template
cp priv/claude_code_mcp.example.json ~/.claude/mcp.json

# Edit with proper paths
sed -i 's|/path/to/prismatic-platform|'$(pwd)'|g' ~/.claude/mcp.json

# Validate after changes
jq empty < ~/.claude/mcp.json && echo "✅ Valid JSON" || echo "❌ Invalid JSON"
```

#### 🔴 Issue: Environment Variables Not Working
**Solutions**:
```bash
# Check environment in server process
ps eww $(pgrep -f "mix run") | tr ' ' '\n' | grep MCP

# Set in Claude Code config instead
{
  "servers": {
    "prismatic-platform": {
      "env": {
        "MCP_TOOL_TIMEOUT": "60000",
        "MCP_ENABLE_VERBOSE_LOGGING": "true"
      }
    }
  }
}

# Or export before starting server
export MCP_TOOL_TIMEOUT=60000
cd apps/prismatic_mcp && mix run --no-halt
```

---

## Advanced Debugging

### Enable Verbose Logging

**Server Side**:
```bash
# Enable all debug logging
export MCP_ENABLE_VERBOSE_LOGGING=true
export ERL_TRACE=true
cd apps/prismatic_mcp && mix run --no-halt

# Check logs
tail -f logs/mcp_server.log
```

**Client Side**:
```bash
# Use verbose flag
claude mcp call --verbose prismatic-platform platform.describe '{}'

# Enable request/response logging
export CLAUDE_DEBUG=true
claude mcp status
```

### Network Debugging

```bash
# Monitor network traffic
sudo tcpdump -i lo0 -A 'port 3333'

# Test with curl for debugging
curl -X POST http://localhost:3333/mcp/jsonrpc \
  -H "Content-Type: application/json" \
  -d '{
    "jsonrpc": "2.0",
    "method": "call_tool",
    "params": {
      "name": "platform.describe",
      "arguments": {}
    },
    "id": 1
  }'

# Check response headers
curl -I http://localhost:3333/mcp/describe
```

### Process Debugging

```bash
# Attach to running Elixir process
iex --sname debug --remsh $(iex --name-only $(pgrep -f "mix run"))

# Check process state
:sys.get_state(Prismatic.MCP.Server)

# Monitor message queue
Process.info(pid, :message_queue_len)
```

---

## Health Check Scripts

### Automated Health Check

Create `scripts/mcp_health_check.sh`:
```bash
#!/bin/bash

set -euo pipefail

echo "🔍 Prismatic MCP Health Check"
echo "================================"

# Color codes
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m' # No Color

# Counters
PASSED=0
FAILED=0

check() {
    local description="$1"
    local command="$2"
    
    echo -n "Testing: $description... "
    
    if eval "$command" > /dev/null 2>&1; then
        echo -e "${GREEN}✅ PASS${NC}"
        ((PASSED++))
        return 0
    else
        echo -e "${RED}❌ FAIL${NC}"
        ((FAILED++))
        return 1
    fi
}

# 1. Server Process Check
check "Server process running" "pgrep -f 'mix run'"

# 2. Port Accessibility
check "Port 3333 accessible" "nc -z localhost 3333"

# 3. HTTP Endpoint Response
check "HTTP endpoint responding" "curl -s --max-time 5 http://localhost:3333/mcp/describe"

# 4. JSON-RPC Endpoint
check "JSON-RPC endpoint working" 'curl -s -X POST http://localhost:3333/mcp/jsonrpc -H "Content-Type: application/json" -d "{\"jsonrpc\":\"2.0\",\"method\":\"describe\",\"id\":1}"'

# 5. Claude Code Tool List
if command -v claude >/dev/null 2>&1; then
    check "Claude Code MCP tools available" "claude mcp tools prismatic-platform"
    
    # 6. Basic Tool Execution
    check "Basic tool execution" "claude mcp call prismatic-platform platform.describe '{}'"
    
    # 7. Foundation Tools Count
    TOOL_COUNT=$(claude mcp tools prismatic-platform 2>/dev/null | jq -r '.tools | length' 2>/dev/null || echo "0")
    if [ "$TOOL_COUNT" = "17" ]; then
        echo -e "Testing: Foundation tools complete... ${GREEN}✅ PASS${NC} ($TOOL_COUNT/17)"
        ((PASSED++))
    else
        echo -e "Testing: Foundation tools complete... ${RED}❌ FAIL${NC} ($TOOL_COUNT/17)"
        ((FAILED++))
    fi
else
    echo -e "Claude Code not found... ${YELLOW}⚠️  SKIP${NC}"
fi

# Summary
echo
echo "================================"
if [ $FAILED -eq 0 ]; then
    echo -e "${GREEN}🎉 All checks passed!${NC} ($PASSED passed)"
    exit 0
else
    echo -e "${RED}💥 $FAILED checks failed${NC} ($PASSED passed, $FAILED failed)"
    echo
    echo "Common fixes:"
    echo "• Start server: cd apps/prismatic_mcp && mix run --no-halt"
    echo "• Check config: cat ~/.claude/mcp.json"
    echo "• Test direct: curl http://localhost:3333/mcp/describe"
    exit 1
fi
```

### Performance Benchmark

Create `scripts/mcp_performance_test.sh`:
```bash
#!/bin/bash

echo "🚀 MCP Performance Benchmark"
echo "============================="

# Test basic tool performance
echo "Testing platform.describe (10 iterations):"
time for i in {1..10}; do
    claude mcp call prismatic-platform platform.describe '{}' > /dev/null
done

echo
echo "Testing file operations (5 iterations):"
time for i in {1..5}; do
    claude mcp call prismatic-platform file.read '{"path": "mix.exs"}' > /dev/null
done

echo
echo "Testing search operations (3 iterations):"
time for i in {1..3}; do
    claude mcp call prismatic-platform search.glob '{"pattern": "*.ex", "base_path": "lib/"}' > /dev/null
done

# Memory usage
echo
echo "Current memory usage:"
ps -o pid,rss,vsz,command -p $(pgrep -f "mix run") | head -2
```

---

## Support & Escalation

### When to Seek Help

Contact support if you experience:
- **Repeated crashes** after following troubleshooting steps
- **Data corruption** or unexpected file modifications
- **Security concerns** related to file access or permissions
- **Performance degradation** that affects daily workflow

### Information to Gather

Before reporting issues, collect:

```bash
# 1. System information
uname -a
elixir --version
claude --version

# 2. Server status
curl -s http://localhost:3333/mcp/describe | jq .

# 3. Configuration
cat ~/.claude/mcp.json | jq .servers.\"prismatic-platform\"

# 4. Recent logs
tail -100 logs/mcp_server.log

# 5. Process information
ps aux | grep "mix run"
lsof -i :3333

# 6. Error reproduction
# Include exact command that failed and complete error output
```

### Contact Information

- **Issues**: [GitLab Issues](https://gitlab.com/korczis/prismatic-platform/-/issues)
- **Discussions**: [GitHub Discussions](https://github.com/korczis/prismatic-platform/discussions)
- **Email**: korczis@gmail.com
- **Documentation**: [CLAUDE_CODE_MCP.md](CLAUDE_CODE_MCP.md)

---

*Troubleshooting guide for Prismatic MCP v2.0.0 | Foundation 17 Tools | 2026-05-23*