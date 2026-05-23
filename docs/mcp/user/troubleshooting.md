# MCP Troubleshooting Guide - Common Issues & Solutions

**Version**: 2.0.0  
**Last Updated**: 2026-05-23  
**Coverage**: Complete troubleshooting for all MCP components  

---

## Overview

This guide provides comprehensive troubleshooting information for the Prismatic Platform MCP system, covering common issues, diagnostic procedures, and solutions across all deployment scenarios.

**Problem Categories**:
- 🔌 **Connection Issues** - Network connectivity and transport problems
- ⚡ **Performance Problems** - Slow responses and timeouts
- 🛠️ **Tool Execution Errors** - Failed tool calls and validation issues
- 🏗️ **Platform Issues** - System health and resource problems
- 🔐 **Authentication & Authorization** - Access and permission issues

---

## Quick Diagnostic Checklist

### 30-Second Health Check
```bash
# 1. Basic connectivity
curl -f http://localhost:4000/api/mcp/health || echo "❌ HTTP endpoint unreachable"

# 2. Platform health
curl -s http://localhost:4000/api/mcp/health | jq '.status' | grep -q "healthy" && echo "✅ Platform healthy" || echo "❌ Platform unhealthy"

# 3. Tool availability  
curl -s http://localhost:4000/api/mcp/tools | jq '.tools | length' || echo "❌ Tools endpoint failed"

# 4. Basic tool execution
curl -s -X POST http://localhost:4000/api/mcp/exec \
  -H "Content-Type: application/json" \
  -d '{"tool": "platform.describe", "arguments": {}}' | jq '.result.name' && echo "✅ Tool execution working" || echo "❌ Tool execution failed"
```

### Claude Code Specific Check
```bash
# Check Claude Code MCP status
claude mcp status

# Test specific server
claude mcp call prismatic-platform platform.describe '{}'

# List available servers
claude mcp servers
```

---

## Connection Issues

### Problem: Claude Code Cannot Connect to MCP Server

#### Symptoms
- `Connection refused` or `Server not responding`
- `MCP server 'prismatic-platform' not found`
- Timeout errors during connection

#### Diagnostic Steps
```bash
# 1. Check if MCP server process is running
ps aux | grep "mix run" | grep -v grep
pgrep -f "prismatic_mcp"

# 2. Check port availability
lsof -i :3333  # stdio MCP port
lsof -i :4000  # HTTP port

# 3. Test direct server startup
cd apps/prismatic_mcp
mix run --no-halt
# Should output: "MCP server started on stdio"
```

#### Solutions

**Solution 1: Server Not Running**
```bash
# Start MCP server
cd apps/prismatic_mcp && mix run --no-halt &
MCP_PID=$!

# Verify startup
sleep 2 && ps -p $MCP_PID > /dev/null && echo "✅ Server started" || echo "❌ Server failed to start"
```

**Solution 2: Path Issues in Claude Code Config**
```bash
# Fix absolute path in configuration
claude config mcp update prismatic-platform \
  --command "cd $(pwd)/apps/prismatic_mcp && mix run --no-halt"

# Or use absolute path directly
claude config mcp update prismatic-platform \
  --command "cd /absolute/path/to/prismatic-platform/apps/prismatic_mcp && mix run --no-halt"
```

**Solution 3: Environment Issues**
```bash
# Ensure proper Elixir environment
export MIX_ENV=dev
export PATH="/usr/local/bin:$PATH"  # Ensure elixir is in PATH

# Test Elixir availability
which elixir || echo "❌ Elixir not found in PATH"
elixir --version || echo "❌ Elixir not working"
```

### Problem: HTTP API Connection Failures

#### Symptoms
- HTTP 500/502/503 responses
- Connection timeouts
- `ECONNREFUSED` errors

#### Diagnostic Steps
```bash
# 1. Check Phoenix server status
curl -I http://localhost:4000/

# 2. Check server logs
tail -f logs/dev.log

# 3. Check system resources
free -h
df -h
top -n 1 | head -20
```

#### Solutions

**Solution 1: Phoenix Server Not Running**
```bash
# Start Phoenix server
mix phx.server

# Or as background service
mix phx.server &
PHOENIX_PID=$!

# Verify health
curl http://localhost:4000/api/mcp/health
```

**Solution 2: Port Conflicts**
```bash
# Check what's using port 4000
sudo netstat -tulpn | grep :4000

# Kill conflicting process
sudo kill -9 $(lsof -ti:4000)

# Start with different port
PORT=4001 mix phx.server
```

**Solution 3: Resource Exhaustion**
```bash
# Check memory usage
free -h

# Check disk space
df -h

# Check process limits
ulimit -a

# Increase limits if needed
ulimit -n 65536  # file descriptors
ulimit -u 32768  # processes
```

---

## Performance Problems

### Problem: Slow Tool Execution

#### Symptoms
- Tool calls taking >10 seconds
- Frequent timeout errors
- High CPU/memory usage

#### Diagnostic Steps
```bash
# 1. Check tool execution time
time curl -X POST http://localhost:4000/api/mcp/exec \
  -H "Content-Type: application/json" \
  -d '{"tool": "platform.describe", "arguments": {}}'

# 2. Check system performance
top -n 1
iostat 1 3
free -h

# 3. Check Elixir VM metrics
curl -s http://localhost:4000/api/mcp/metrics | jq '.performance'
```

#### Solutions

**Solution 1: Optimize Worker Pool Configuration**
```elixir
# config/config.exs or config/dev.exs
config :prismatic_mcp,
  # Increase worker pools
  foundation_worker_pool_size: System.schedulers_online() * 4,
  legacy_worker_pool_size: System.schedulers_online() * 2,
  
  # Optimize timeouts
  tool_timeout_ms: 15_000,  # Reduce from default 30s
  
  # Enable caching
  cache_enabled: true,
  cache_ttl_foundation: :timer.minutes(10)  # Increase from 5min
```

**Solution 2: Database Performance Tuning**
```bash
# Check database connections
psql -c "SELECT count(*) FROM pg_stat_activity;"

# Check slow queries
psql -c "
  SELECT query, mean_exec_time, calls 
  FROM pg_stat_statements 
  ORDER BY mean_exec_time DESC 
  LIMIT 10;
"

# Optimize database configuration
# Edit postgresql.conf:
shared_buffers = 256MB
effective_cache_size = 1GB
work_mem = 4MB
maintenance_work_mem = 64MB
```

**Solution 3: System Resource Optimization**
```bash
# Increase system limits
echo "* soft nofile 65536" >> /etc/security/limits.conf
echo "* hard nofile 65536" >> /etc/security/limits.conf

# Optimize VM settings for Elixir
export ERL_FLAGS="+P 1048576 +Q 65536 +A 64"
mix phx.server
```

### Problem: Memory Issues

#### Symptoms
- Out of memory errors
- Process crashes
- Gradual memory increase

#### Diagnostic Steps
```bash
# 1. Check memory usage by process
ps aux --sort=-%mem | head -10

# 2. Check Elixir VM memory
curl -s http://localhost:4000/api/mcp/health?verbose=true | jq '.memory_mb'

# 3. Monitor memory over time
watch -n 5 'free -h'
```

#### Solutions

**Solution 1: Configure Memory Limits**
```bash
# Set Elixir VM memory limit
export ERL_FLAGS="+MBas aobf +MHas aobf +MMmcs 30 +P 1048576 +Q 65536 +A 64"

# Start with memory limits
ulimit -v 4194304  # 4GB virtual memory limit
mix phx.server
```

**Solution 2: Enable Garbage Collection Tuning**
```elixir
# config/config.exs
config :kernel,
  start_pg2: true,
  start_timer: true

# VM configuration
# Add to vm.args file:
+hms 64
+hmbs 64
+P 1048576
+Q 65536
```

---

## Tool Execution Errors

### Problem: Tool Validation Failures

#### Symptoms
- `Invalid parameters` errors
- Schema validation failures
- `Tool not found` errors

#### Diagnostic Steps
```bash
# 1. List available tools
curl -s http://localhost:4000/api/mcp/tools | jq '.tools[].name'

# 2. Check tool schema
curl -s http://localhost:4000/api/mcp/tools | jq '.tools[] | select(.name == "platform.describe")'

# 3. Test with minimal parameters
curl -X POST http://localhost:4000/api/mcp/exec \
  -H "Content-Type: application/json" \
  -d '{"tool": "platform.describe", "arguments": {}}'
```

#### Solutions

**Solution 1: Correct Parameter Format**
```bash
# ❌ Wrong - missing arguments object
curl -d '{"tool": "runtime.health"}'

# ✅ Correct - with arguments object
curl -d '{"tool": "runtime.health", "arguments": {}}'

# ✅ Correct - with parameters
curl -d '{"tool": "runtime.health", "arguments": {"verbose": true}}'
```

**Solution 2: Fix Tool Name Issues**
```bash
# ❌ Wrong - incorrect tool name
curl -d '{"tool": "platform_describe", "arguments": {}}'

# ✅ Correct - proper tool name
curl -d '{"tool": "platform.describe", "arguments": {}}'
```

**Solution 3: Parameter Type Validation**
```bash
# ❌ Wrong - string instead of boolean
curl -d '{"tool": "runtime.health", "arguments": {"verbose": "true"}}'

# ✅ Correct - proper boolean
curl -d '{"tool": "runtime.health", "arguments": {"verbose": true}}'

# ❌ Wrong - number as string
curl -d '{"tool": "search.glob", "arguments": {"limit": "10"}}'

# ✅ Correct - proper number
curl -d '{"tool": "search.glob", "arguments": {"limit": 10}}'
```

### Problem: Tool Execution Timeouts

#### Symptoms
- `Tool execution timeout` errors
- Requests hanging indefinitely
- Partial responses

#### Diagnostic Steps
```bash
# 1. Test with shorter timeout
timeout 5s curl -X POST http://localhost:4000/api/mcp/exec \
  -H "Content-Type: application/json" \
  -d '{"tool": "compile.check", "arguments": {}}'

# 2. Check long-running processes
ps aux | grep mix | grep -v grep

# 3. Monitor resource usage during execution
top -p $(pgrep -f "mix phx.server")
```

#### Solutions

**Solution 1: Increase Timeout Configuration**
```elixir
# config/config.exs
config :prismatic_mcp,
  # Tool-specific timeouts
  tool_timeout_ms: 120_000,  # Increase to 2 minutes
  
  # Network timeouts
  http_timeout: 60_000,
  
  # Specific tool timeouts
  tool_timeouts: %{
    "compile.check" => 180_000,  # 3 minutes for compilation
    "test.run" => 300_000,       # 5 minutes for tests
    "credo.check" => 120_000     # 2 minutes for analysis
  }
```

**Solution 2: Client-Side Timeout Configuration**

For Claude Code:
```json
{
  "servers": {
    "prismatic-platform": {
      "timeout": 120000,
      "command": "...",
      "transport": {"type": "stdio"}
    }
  }
}
```

For HTTP clients:
```javascript
// JavaScript
const response = await fetch(url, {
  method: 'POST',
  timeout: 120000,  // 2 minutes
  body: JSON.stringify(payload)
});

// Python
import requests
response = requests.post(url, json=payload, timeout=120)
```

---

## Platform Issues

### Problem: Platform Health Issues

#### Symptoms
- Health check returns `unhealthy`
- System components failing
- Database connection errors

#### Diagnostic Steps
```bash
# 1. Detailed health check
curl -s http://localhost:4000/api/mcp/health?detailed=true | jq '.'

# 2. Check component status
curl -s http://localhost:4000/api/mcp/health | jq '.components'

# 3. Check system dependencies
pg_isready -h localhost -p 5432
redis-cli ping
```

#### Solutions

**Solution 1: Database Issues**
```bash
# Check PostgreSQL status
sudo systemctl status postgresql
sudo systemctl start postgresql

# Check connection
psql -h localhost -p 5432 -U postgres -c "SELECT version();"

# Fix connection issues
export DATABASE_URL="postgresql://postgres:password@localhost:5432/prismatic_dev"
```

**Solution 2: Redis Issues**
```bash
# Check Redis status
sudo systemctl status redis
sudo systemctl start redis

# Test Redis connectivity
redis-cli ping
# Expected: PONG

# Check Redis configuration
redis-cli CONFIG GET "*"
```

**Solution 3: Dependency Resolution**
```bash
# Update dependencies
mix deps.get
mix deps.update --all

# Recompile with force
mix deps.compile --force
mix compile --force
```

### Problem: Application Crashes

#### Symptoms
- Server suddenly stops responding
- Process exits with error codes
- Out of memory crashes

#### Diagnostic Steps
```bash
# 1. Check crash logs
tail -f logs/dev.log
tail -f logs/error.log

# 2. Check system logs
sudo journalctl -f -u prismatic

# 3. Check dmesg for system-level issues
sudo dmesg | tail -20
```

#### Solutions

**Solution 1: Memory-Related Crashes**
```bash
# Check available memory
free -h

# Increase swap if needed
sudo swapon --show
sudo fallocate -l 2G /swapfile
sudo chmod 600 /swapfile
sudo mkswap /swapfile
sudo swapon /swapfile

# Configure VM for low memory
export ERL_FLAGS="+MBas aobf +MHas aobf +MMmcs 30"
```

**Solution 2: Process Limit Issues**
```bash
# Check current limits
ulimit -a

# Increase process limits
ulimit -n 65536
ulimit -u 32768

# Make permanent in /etc/security/limits.conf
echo "* soft nofile 65536" >> /etc/security/limits.conf
echo "* hard nofile 65536" >> /etc/security/limits.conf
```

---

## Authentication & Authorization Issues

### Problem: Authentication Failures

#### Symptoms
- `401 Unauthorized` responses
- `Invalid token` errors
- Authentication timeouts

#### Diagnostic Steps
```bash
# 1. Check if authentication is enabled
curl -s http://localhost:4000/api/mcp/describe | jq '.auth_required'

# 2. Test without authentication
curl -H "Authorization: Bearer invalid_token" \
  http://localhost:4000/api/mcp/exec

# 3. Check token format
echo "JWT_TOKEN" | base64 -d | jq '.'
```

#### Solutions

**Solution 1: Disable Authentication for Development**
```elixir
# config/dev.exs
config :prismatic_mcp,
  auth_enabled: false,  # Disable for development
  require_auth: false
```

**Solution 2: Generate Valid Authentication Token**
```bash
# Generate JWT token for development
iex -S mix

# In IEx:
token = Prismatic.MCP.Auth.generate_token("dev_user", %{
  permissions: [:read, :write, :execute]
})
```

**Solution 3: Configure Bearer Token Authentication**
```bash
# Set environment variable
export MCP_AUTH_TOKEN="your_secret_token"

# Use in requests
curl -H "Authorization: Bearer your_secret_token" \
  http://localhost:4000/api/mcp/exec
```

---

## Debug Mode & Verbose Logging

### Enable Debug Logging

```elixir
# config/dev.exs
config :logger, :console,
  level: :debug,
  format: "$time $metadata[$level] $message\n",
  metadata: [:request_id, :mcp_tool, :user_id]

config :prismatic_mcp,
  verbose_logging: true,
  log_tool_execution: true,
  log_cache_operations: true
```

### Debug Tool Execution

```bash
# Enable verbose MCP logging
export MCP_ENABLE_VERBOSE_LOGGING=true

# Start with debug output
DEBUG=1 mix phx.server

# Or in IEx for interactive debugging
iex -S mix phx.server
```

### Interactive Debugging in IEx

```elixir
# Start IEx session
iex -S mix

# Test tool execution directly
Prismatic.MCP.Foundation.platform_describe(%{})

# Test with parameters
Prismatic.MCP.Foundation.runtime_health(%{"verbose" => true})

# Check tool registry
Prismatic.MCP.ToolRegistry.list_tools()

# Test cache operations
Prismatic.MCP.Cache.get(:mcp_tool_cache, "test_key")
```

### Advanced Debugging

```bash
# Enable Elixir process tracing
export ERL_FLAGS="+P 1048576 +Q 65536 +K true +sbwt none +swt low"

# Enable system tracing (Linux)
sudo strace -p $(pgrep -f "mix phx.server")

# Enable network debugging
sudo tcpdump -i lo -w mcp_traffic.pcap port 4000

# Analyze with Wireshark
wireshark mcp_traffic.pcap
```

---

## Performance Profiling

### Elixir Application Profiling

```elixir
# In IEx session
:fprof.start()
:fprof.apply(Prismatic.MCP.Foundation, :platform_describe, [%{}])
:fprof.profile()
:fprof.analyse()
```

### System Performance Monitoring

```bash
# Monitor system resources
htop

# Monitor I/O
iotop

# Monitor network
iftop

# Monitor disk usage
iostat -x 1

# Monitor memory
vmstat 1

# Generate performance report
sar -A > system_performance.log
```

### Database Performance

```sql
-- Enable query logging
ALTER SYSTEM SET log_statement = 'all';
ALTER SYSTEM SET log_min_duration_statement = 100;
SELECT pg_reload_conf();

-- Monitor slow queries
SELECT query, mean_exec_time, calls
FROM pg_stat_statements
ORDER BY mean_exec_time DESC
LIMIT 10;
```

---

## Emergency Recovery Procedures

### Complete System Recovery

```bash
# 1. Stop all services
sudo systemctl stop prismatic
sudo systemctl stop postgresql
sudo systemctl stop redis

# 2. Clear temporary files
rm -rf tmp/*
rm -rf _build/dev
rm -rf deps/

# 3. Reinstall dependencies
mix deps.get
mix deps.compile

# 4. Reset database
mix ecto.drop
mix ecto.create
mix ecto.migrate

# 5. Restart services
sudo systemctl start postgresql
sudo systemctl start redis
sudo systemctl start prismatic

# 6. Verify health
curl http://localhost:4000/api/mcp/health
```

### Configuration Reset

```bash
# Backup current configuration
cp -r config config.backup.$(date +%Y%m%d_%H%M%S)

# Reset to defaults
git checkout config/

# Reset Claude Code MCP configuration
rm ~/.claude/mcp.json
claude config mcp add prismatic-platform --transport stdio \
  --command "cd $(pwd)/apps/prismatic_mcp && mix run --no-halt"
```

---

## Getting Help

### Log Collection for Support

```bash
#!/bin/bash
# scripts/collect_logs.sh

LOG_DIR="mcp_debug_$(date +%Y%m%d_%H%M%S)"
mkdir -p $LOG_DIR

# Collect application logs
cp logs/*.log $LOG_DIR/

# Collect system information
uname -a > $LOG_DIR/system_info.txt
free -h > $LOG_DIR/memory_info.txt
df -h > $LOG_DIR/disk_info.txt
ps aux > $LOG_DIR/process_info.txt

# Collect configuration
cp config/*.exs $LOG_DIR/
cp ~/.claude/mcp.json $LOG_DIR/claude_mcp_config.json 2>/dev/null || true

# Collect health check output
curl -s http://localhost:4000/api/mcp/health?detailed=true > $LOG_DIR/health_check.json

# Create archive
tar czf $LOG_DIR.tar.gz $LOG_DIR
rm -rf $LOG_DIR

echo "Debug information collected in: $LOG_DIR.tar.gz"
```

### Support Channels

1. **Documentation**: Check [Complete MCP Documentation](../README.md)
2. **GitHub Issues**: [Report bugs](https://github.com/korczis/prismatic-platform/issues)
3. **GitLab Issues**: [Enterprise support](https://gitlab.com/korczis/prismatic-platform/-/issues)
4. **Community Discussions**: [Join discussions](https://github.com/korczis/prismatic-platform/discussions)

### Contact Information

- **Maintainer**: [Tomáš Korcak (korczis)](https://github.com/korczis)
- **Email**: korczis@gmail.com
- **LinkedIn**: [linkedin.com/in/korczis](https://linkedin.com/in/korczis)

---

*Complete MCP Troubleshooting Guide | Version 2.0.0*  
*Comprehensive diagnostics | Emergency recovery | Production support*