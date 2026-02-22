# Prismatic Platform Failure Modes Guide

**Version**: 1.0.0
**Date**: 2025-12-28
**Purpose**: Common failure modes, detection, and recovery procedures

## Overview

This document catalogs observed failure modes in the Prismatic Platform, their symptoms, root causes, detection methods, and recovery procedures. Use this guide for troubleshooting production issues and implementing preventive measures.

## Critical System Failures

### 1. Supervision Tree Cascade Failure

**Symptoms**:
- Application won't start
- GenServer crashes in supervision tree
- `{:error, {:shutdown, {:failed_to_start_child, ...}}}` errors
- Multiple child processes failing simultaneously

**Root Causes**:
- Shared resource initialization failure (Phoenix.PubSub, PostgreSQL)
- Circular dependency in supervision tree
- Database connection pool exhaustion
- Missing environment variables

**Detection**:
```bash
# Check supervision tree health
mix run -e "IO.inspect(Supervisor.which_children(Prismatic.Supervisor))"

# Check application status
mix run -e "IO.inspect(Application.started_applications())"

# Verify shared resources
mix run -e "IO.inspect(Process.whereis(Prismatic.PubSub))"
```

**Recovery**:
```bash
# 1. Check database connectivity
mix run -e "Ecto.Adapters.SQL.query!(Prismatic.Repo, \"SELECT 1\")"

# 2. Restart with supervision tree debugging
MIX_ENV=dev mix phx.server --verbose

# 3. If database issues, reset connections
mix ecto.migrate
mix run -e "Prismatic.Repo.query!(\"SELECT pg_terminate_backend(pid) FROM pg_stat_activity WHERE state = 'idle'\")"

# 4. Emergency recovery: kill all beam processes
pkill -f beam && sleep 5 && mix phx.server
```

### 2. Memory Exhaustion (Atom Table)

**Symptoms**:
- `system_limit` errors
- `no more index entries in atom_tab` messages
- Application becomes unresponsive
- Memory usage continuously increasing

**Root Causes**:
- `String.to_atom/1` with user input
- Dynamic module creation
- Large number of ETS tables with atom names
- Agent state with dynamic atom keys

**Detection**:
```elixir
# Check atom count
:erlang.system_info(:atom_count)
# Limit is typically 1,048,576

# Monitor memory
:erlang.memory()
[:atom, :atom_used]

# Identify sources in IEx
:observer.start()
# Go to Memory Allocators tab
```

**Recovery**:
```bash
# 1. Immediate: Restart application
mix run -e "System.halt(0)"

# 2. Find violations (permanent fix)
mix quality.gates --category memory_safety

# 3. Safe atom usage patterns
# Use String.to_existing_atom/1 instead of String.to_atom/1
# Pre-define allowed atoms in module attributes
```

**Prevention**:
```elixir
# Safe pattern - whitelist approach
@allowed_atoms [:user, :admin, :guest]

def safe_atom_conversion(string) when is_binary(string) do
  case string do
    "user" -> {:ok, :user}
    "admin" -> {:ok, :admin}
    "guest" -> {:ok, :guest}
    _ -> {:error, :invalid_atom}
  end
end
```

### 3. PostgreSQL Connection Pool Exhaustion

**Symptoms**:
- `DBConnection.ConnectionError` timeout errors
- Slow database queries
- Web requests hanging
- `:checkout_timeout` errors

**Root Causes**:
- Too many concurrent requests
- Long-running transactions not closed
- Connection leaks in error conditions
- Pool size too small for load

**Detection**:
```bash
# Check pool status
mix run -e "IO.inspect(Ecto.Adapter.lookup_meta(Prismatic.Repo))"

# Monitor active connections
mix run -e "Prismatic.Repo.query!(\"SELECT count(*) FROM pg_stat_activity WHERE state = 'active'\")" |> IO.inspect()

# Check pool configuration
grep -r "pool_size" config/
```

**Recovery**:
```bash
# 1. Emergency: Kill idle connections
mix run -e "Prismatic.Repo.query!(\"SELECT pg_terminate_backend(pid) FROM pg_stat_activity WHERE state = 'idle' AND state_change < now() - interval '5 minutes'\")"

# 2. Restart application to reset pool
mix run -e "Application.stop(:prismatic)" && mix phx.server

# 3. Increase pool size temporarily
# Edit config/prod.exs: pool_size: 20 (from 10)

# 4. Monitor for connection leaks
mix run -e ":timer.apply_interval(5000, IO, :puts, [\"Connections: #{Ecto.Adapters.SQL.Sandbox.pool_size(Prismatic.Repo)}\"])"
```

### 4. OSINT Source API Rate Limiting

**Symptoms**:
- `429 Too Many Requests` HTTP errors
- Slow investigation completion
- Missing intelligence data
- Circuit breaker OPEN status

**Root Causes**:
- API quota exhausted
- Burst requests exceeding rate limits
- Missing rate limiting implementation
- Shared API keys across instances

**Detection**:
```bash
# Check circuit breaker status
mix run -e "IO.inspect(Prismatic.CircuitBreaker.status())"

# Monitor rate limit counters
mix run -e "Prismatic.RateLimiter.status() |> IO.inspect()"

# Check API error logs
grep "429\|rate" _build/dev/logs/prismatic.log
```

**Recovery**:
```bash
# 1. Check remaining quotas
curl -H "Authorization: Bearer $API_KEY" https://api.service.com/quota

# 2. Reset circuit breakers
mix run -e "Prismatic.CircuitBreaker.reset_all()"

# 3. Implement exponential backoff
# Add to config: rate_limit_backoff: [initial: 1000, max: 60000, factor: 2]

# 4. Emergency: Use backup API keys
export BACKUP_API_KEY="alternate_key"
mix phx.server
```

## OTP Process Failures

### 5. GenServer State Corruption

**Symptoms**:
- `{:bad_return_value, ...}` errors
- Inconsistent behavior from same process
- Handle_call/cast pattern match failures

**Root Causes**:
- Race conditions in state updates
- Invalid state transitions
- Concurrent access without proper locking

**Detection**:
```elixir
# Inspect GenServer state
:sys.get_state(pid)

# Check process message queue
:erlang.process_info(pid, :message_queue_len)

# Monitor process crashes
:observer.start()
# Applications tab -> Processes
```

**Recovery**:
```bash
# 1. Restart specific GenServer
mix run -e "Supervisor.restart_child(Prismatic.Supervisor, ProcessName)"

# 2. Inspect and repair state
mix run -e ":sys.replace_state(pid, fn _bad_state -> %{initial: :state} end)"

# 3. Full application restart if persistent
mix run -e "Application.restart(:prismatic)"
```

### 6. ETS Table Access Violations

**Symptoms**:
- `ArgumentError` on ETS operations
- `badarg` errors in ETS calls
- Table suddenly disappears

**Root Causes**:
- Process owning table crashed
- Table deleted by wrong process
- Concurrent access to non-public table
- Table name collision

**Detection**:
```elixir
# List all ETS tables
:ets.all()

# Check table info
:ets.info(:table_name)

# Find table owner
:ets.info(:table_name, :owner)
```

**Recovery**:
```bash
# 1. Recreate table with supervision
mix run -e "Supervisor.restart_child(Prismatic.Supervisor, EtsManagerProcess)"

# 2. Check table configuration
grep -r "ets:new" apps/
grep -r "public\|protected\|private" apps/

# 3. Fix ownership (make table public)
# :ets.new(:table_name, [:public, :named_table])
```

## Web Interface Failures

### 7. LiveView Mount Failures

**Symptoms**:
- Blank pages in browser
- JavaScript console errors
- WebSocket connection failures
- "Loading..." that never completes

**Root Causes**:
- LiveView process crash during mount
- Missing assigns in socket
- Database timeout during mount
- Authorization failure

**Detection**:
```bash
# Check LiveView processes
mix run -e "Supervisor.which_children(PrismaticWeb.Endpoint)" |> grep -i live

# Monitor WebSocket connections
tail -f _build/dev/logs/prismatic.log | grep -i websocket

# Check browser console
# Open browser dev tools -> Console tab
```

**Recovery**:
```bash
# 1. Clear LiveView sessions
mix run -e "PrismaticWeb.Endpoint.clear_sessions()"

# 2. Restart web endpoint
mix run -e "Supervisor.restart_child(PrismaticWeb.Supervisor, PrismaticWeb.Endpoint)"

# 3. Check assigns in mount
# Add debugging: IO.inspect(socket.assigns, label: "Mount assigns")

# 4. Browser hard refresh
# Ctrl+Shift+R or Cmd+Shift+R
```

### 8. Phoenix Endpoint Overload

**Symptoms**:
- HTTP requests timing out
- "Server too busy" responses
- High CPU usage
- Cowboy acceptor pool exhausted

**Root Causes**:
- Too many concurrent connections
- Slow database queries blocking requests
- Memory leaks in request handling
- DDoS or traffic spike

**Detection**:
```bash
# Check active connections
netstat -an | grep :4000 | wc -l

# Monitor request times
tail -f _build/dev/logs/prismatic.log | grep "Sent 200"

# Check system resources
top -p $(pgrep beam)
```

**Recovery**:
```bash
# 1. Emergency: Restart endpoint
mix run -e "Supervisor.restart_child(PrismaticWeb.Supervisor, PrismaticWeb.Endpoint)"

# 2. Increase connection limits
# config/prod.exs: http: [port: 4000, pool_size: 200]

# 3. Add rate limiting
# Implement Plug for request throttling

# 4. Scale horizontally
# Deploy additional instances behind load balancer
```

## Storage System Failures

### 9. Redis Connection Failures

**Symptoms**:
- Session data loss
- Cache misses for all keys
- Authentication issues
- Redix connection errors

**Root Causes**:
- Redis server crash or restart
- Network connectivity issues
- Redis memory exhaustion
- Authentication configuration

**Detection**:
```bash
# Test Redis connectivity
redis-cli ping
# Should return: PONG

# Check memory usage
redis-cli info memory

# Monitor connections
redis-cli info clients
```

**Recovery**:
```bash
# 1. Restart Redis service
brew services restart redis
# or: systemctl restart redis

# 2. Clear Redis data if corrupted
redis-cli FLUSHALL

# 3. Restart application Redis pool
mix run -e "Supervisor.restart_child(Prismatic.Supervisor, Prismatic.Cache.Redis)"

# 4. Fallback to ETS cache
# Configure fallback in cache adapter
```

### 10. Meilisearch Index Corruption

**Symptoms**:
- Search queries return empty results
- Indexing operations fail
- HTTP 400 errors from Meilisearch
- Inconsistent search relevance

**Root Causes**:
- Incomplete index updates
- Schema mismatches
- Meilisearch server crash during indexing
- Disk space exhaustion

**Detection**:
```bash
# Check Meilisearch status
curl http://localhost:7700/health

# List indexes
curl http://localhost:7700/indexes

# Check index stats
curl http://localhost:7700/indexes/investigations/stats
```

**Recovery**:
```bash
# 1. Restart Meilisearch
brew services restart meilisearch

# 2. Recreate corrupted index
curl -X DELETE http://localhost:7700/indexes/investigations
mix run -e "PrismaticSearch.create_index(:investigations)"

# 3. Reindex data
mix run -e "PrismaticSearch.reindex_all()"

# 4. Verify index health
curl http://localhost:7700/indexes/investigations/search -d '{"q": "test"}'
```

## Agent System Failures

### 11. Agent Task Execution Timeouts

**Symptoms**:
- Tasks never complete
- Agent processes accumulating
- Memory usage growing
- Orchestration failures

**Root Causes**:
- Infinite loops in agent code
- Network timeouts to external services
- Deadlocks in agent coordination
- Resource exhaustion

**Detection**:
```bash
# List running agent tasks
mix run -e "Prismatic.Agents.active_tasks() |> IO.inspect()"

# Check task timeouts
grep -r "timeout" _build/dev/logs/prismatic.log

# Monitor agent memory
mix run -e ":observer.start()" # Processes tab
```

**Recovery**:
```bash
# 1. Kill stuck agent processes
mix run -e "Prismatic.Agents.kill_stuck_tasks()"

# 2. Adjust timeouts
# config/config.exs: agent_timeout: 300_000 (5 minutes)

# 3. Restart agent supervisor
mix run -e "Supervisor.restart_child(Prismatic.Supervisor, Prismatic.Agents.Supervisor)"

# 4. Emergency: Kill all agent processes
pkill -f "agent_worker"
```

### 12. MCP Server Communication Failure

**Symptoms**:
- JSON-RPC requests failing
- Tool execution errors
- Blackboard synchronization issues
- Cross-instance coordination lost

**Root Causes**:
- Network connectivity issues
- MCP server process crash
- Protocol version mismatch
- Authentication token expiry

**Detection**:
```bash
# Test MCP connectivity
curl -X POST http://localhost:3000/api/mcp \
  -H "Content-Type: application/json" \
  -d '{"jsonrpc":"2.0","id":1,"method":"tools/list"}'

# Check MCP server logs
tail -f _build/dev/logs/mcp_server.log

# Verify authentication
echo $MCP_TOKEN
```

**Recovery**:
```bash
# 1. Restart MCP server
mix run -e "Supervisor.restart_child(Prismatic.MCP.Supervisor, Prismatic.MCP.Server)"

# 2. Refresh authentication token
export MCP_TOKEN="new_token"

# 3. Reset blackboard state
mix run -e "Prismatic.MCP.Blackboard.clear_all()"

# 4. Verify tool availability
mix run -e "Prismatic.MCP.list_tools() |> IO.inspect()"
```

## Preventive Measures

### Health Monitoring

**Implement comprehensive health checks**:
```bash
# Add to supervision tree
{Prismatic.HealthCheck, interval: 30_000}

# Endpoint: GET /health/deep
# Checks: Database, Redis, Meilisearch, MCP, Agent system
```

### Circuit Breakers

**Protect external dependencies**:
```elixir
defmodule Prismatic.CircuitBreaker do
  def call(service, fun) when is_atom(service) do
    case get_state(service) do
      :closed ->
        try_call(service, fun)
      :open ->
        {:error, :circuit_open}
      :half_open ->
        try_recovery(service, fun)
    end
  end
end
```

### Automated Recovery

**Self-healing capabilities**:
```bash
# Cron job: Every 5 minutes
*/5 * * * * cd /app && mix run -e "Prismatic.SelfHeal.check_and_repair()"

# Health check: Every 30 seconds
*/30 * * * * cd /app && mix run -e "Prismatic.HealthCheck.verify_all() || exit 1"
```

## Emergency Contacts & Escalation

### Critical Issues (P0)
- Application completely down
- Data corruption detected
- Security breach
- **Action**: Call emergency number, page oncall

### High Issues (P1)
- Significant feature not working
- Performance severely degraded
- **Action**: File urgent ticket, notify team

### Medium Issues (P2)
- Minor feature impacted
- Workaround available
- **Action**: File standard ticket

## Recovery Time Objectives (RTO)

| Component | Target RTO | Maximum Downtime |
|-----------|------------|------------------|
| Web Interface | 5 minutes | 15 minutes |
| Database | 10 minutes | 30 minutes |
| OSINT Sources | 15 minutes | 1 hour |
| Agent System | 5 minutes | 15 minutes |
| Full Platform | 20 minutes | 1 hour |

## Runbook Template

For each new failure mode discovered:

```markdown
### X. [Failure Name]

**Symptoms**: What users/operators observe
**Root Causes**: Why this happens
**Detection**: How to identify and diagnose
**Recovery**: Step-by-step fix procedure
**Prevention**: How to avoid recurrence

**Last Updated**: Date
**Severity**: Critical/High/Medium/Low
**Frequency**: How often this occurs
```

---

## Related Documents

- `docs/OPERATIONS.md` - Production operations guide
- `docs/ARCHITECTURE.md` - System architecture
- `docs/ONBOARDING.md` - New developer guide
- `.claude/protocols/emergency-response.md` - Emergency procedures

---

**Document Status**: Living Document - Updated after each major incident
**Next Review**: 2025-01-28
**Maintainer**: Platform Reliability Team
**Version**: 1.0.0

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
