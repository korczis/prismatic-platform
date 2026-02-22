# Prismatic Platform - Operations Guide

**Version**: 1.0.0
**Last Updated**: 2025-10-30
**Maintainer**: Platform Operations Team

---

## Table of Contents

1. [Server Operations](#server-operations)
2. [Health Monitoring](#health-monitoring)
3. [Database Management](#database-management)
4. [Agent System](#agent-system)
5. [Emergency Procedures](#emergency-procedures)
6. [Troubleshooting](#troubleshooting)

---

## Server Operations

### Starting the Server

**Development Mode**:
```bash
# Standard startup
mix phx.server

# With interactive shell (recommended for debugging)
iex -S mix phx.server

# Access at: http://localhost:4000
```

**Production Mode**:
```bash
# Compile production assets
MIX_ENV=prod mix assets.deploy

# Create release
MIX_ENV=prod mix release

# Start release
_build/prod/rel/prismatic/bin/prismatic start
```

### Stopping the Server

**Development**:
```bash
# From iex session
Ctrl+C, then 'a' (abort)

# Or graceful shutdown
System.stop()
```

**Production**:
```bash
_build/prod/rel/prismatic/bin/prismatic stop
```

### Server Health Check

```bash
# Quick health check
curl http://localhost:4000/api/health

# Expected response:
# {"status": "healthy", "timestamp": "2025-10-30T19:30:00Z"}
```

---

## Health Monitoring

### Real-time Dashboards

**Primary Dashboard**: http://localhost:4000/dashboard
- Operations per second
- System health overview
- Active adapters status
- Live performance metrics

**System Health Dashboards**:
- CPU: http://localhost:4000/system/cpu
- Memory: http://localhost:4000/system/memory
- Storage: http://localhost:4000/system/storage

**Analytics Dashboards**:
- Operations: http://localhost:4000/analytics/operations
- Latency: http://localhost:4000/analytics/latency

### Database Health

**Check PostgreSQL Status**:
```bash
# Via psql
psql -U postgres -d prismatic_dev -c "SELECT version();"

# Check cache hit ratio (should be >95%)
psql -U postgres -d prismatic_dev -c "
  SELECT
    sum(heap_blks_read) as heap_read,
    sum(heap_blks_hit) as heap_hit,
    sum(heap_blks_hit) / (sum(heap_blks_hit) + sum(heap_blks_read)) AS ratio
  FROM pg_statio_user_tables;
"

# Current baseline: 99.97% cache hit ratio ✅
```

**Connection Pool Status**:
```elixir
# From iex session
:sys.get_state(Prismatic.Repo)
```

### Agent System Health

**Check Agent Status**:
```bash
# List all loaded agents
mix agents.list

# Check agent registry
curl http://localhost:4000/api/agents/status

# View agent activity
tail -f log/agent_activity.log
```

---

## Database Management

### Migrations

**Run Migrations**:
```bash
# Development
mix ecto.migrate

# Specific environment
MIX_ENV=test mix ecto.migrate
MIX_ENV=prod mix ecto.migrate
```

**Rollback Migrations**:
```bash
# Rollback last migration
mix ecto.rollback

# Rollback specific number of migrations
mix ecto.rollback --step 3

# Rollback to specific version
mix ecto.rollback --to 20231015120000
```

### Backup and Restore

**Create Backup**:
```bash
# Full database backup
pg_dump -U postgres prismatic_dev > backup_$(date +%Y%m%d_%H%M%S).sql

# Compressed backup
pg_dump -U postgres prismatic_dev | gzip > backup_$(date +%Y%m%d_%H%M%S).sql.gz
```

**Restore Backup**:
```bash
# Drop and recreate database (⚠️ DESTRUCTIVE)
mix ecto.drop && mix ecto.create

# Restore from backup
psql -U postgres prismatic_dev < backup_20251030_193000.sql

# Or from compressed
gunzip -c backup_20251030_193000.sql.gz | psql -U postgres prismatic_dev
```

### Database Reset (Development Only)

```bash
# ⚠️ WARNING: Destroys all data
mix ecto.reset

# Equivalent to:
# mix ecto.drop && mix ecto.create && mix ecto.migrate && mix run priv/repo/seeds.exs
```

---

## Agent System

### Agent Registry

**Total Agents**: 178 specialized agents
**Categories**:
- Supreme Command (4 agents)
- Strategic Command (8 agents)
- Tactical Command (12 agents)
- Domain Specialists (40+ agents)
- Elite Commandos (30+ agents)
- Tactical Squads (84+ agents)

### Managing Agents

**View Active Agents**:
```elixir
# From iex session
Prismatic.Agents.Registry.list_active()
```

**Load Specific Agent**:
```elixir
Prismatic.Agents.load("supreme-coordinator")
```

**Agent Coordination via MCP**:
```bash
# Check MCP status
curl http://localhost:4000/api/mcp/state

# View agent coordination topics
# - mcp:system
# - mcp:agents
# - mcp:coordination
# - mcp:artifacts
```

### Agent Task Execution

**Via iex**:
```elixir
# Execute agent task
Prismatic.Agents.execute("hit-and-run-specialist", %{
  task: "eliminate_warnings",
  target_file: "apps/prismatic_web/lib/some_file.ex"
})
```

**Via HTTP API**:
```bash
curl -X POST http://localhost:4000/api/mcp/exec \
  -H "Content-Type: application/json" \
  -d '{
    "agent": "supreme-coordinator",
    "task": "coordinate_optimization",
    "params": {}
  }'
```

---

## Emergency Procedures

### Critical System Failure

**1. Immediate Assessment**
```bash
# Check if server is running
ps aux | grep beam

# Check PostgreSQL
pg_isready -U postgres

# Check logs
tail -n 100 log/dev.log
```

**2. Emergency Restart**
```bash
# Stop all BEAM processes
pkill -9 beam.smp

# Restart PostgreSQL (if needed)
brew services restart postgresql@17  # macOS
# or
sudo systemctl restart postgresql    # Linux

# Restart Phoenix server
iex -S mix phx.server
```

**3. Validate Recovery**
```bash
# Health check
curl http://localhost:4000/api/health

# Database connectivity
mix ecto.migrate

# Agent system
curl http://localhost:4000/api/agents/status
```

### Database Connection Issues

**Symptoms**:
- "Unable to connect to database"
- "Connection refused" errors
- Timeout on database operations

**Resolution**:
```bash
# 1. Check PostgreSQL status
pg_isready -U postgres

# 2. Restart PostgreSQL
brew services restart postgresql@17  # macOS

# 3. Verify connection settings
cat config/dev.exs | grep -A 10 "Repo"

# 4. Test connection
psql -U postgres -d prismatic_dev -c "SELECT 1;"

# 5. Restart Phoenix
iex -S mix phx.server
```

### Out of Memory

**Symptoms**:
- "Killed: 9" messages
- BEAM process crashes
- System slowdown

**Resolution**:
```bash
# 1. Stop server
pkill -9 beam.smp

# 2. Check available memory
free -h  # Linux
vm_stat  # macOS

# 3. Clear build artifacts
rm -rf _build/
mix deps.clean --all
mix deps.get
mix compile

# 4. Restart with memory limits
elixir --erl "+MBas aoffcaobf +MHas aoffcaobf +Meamin 0" -S mix phx.server
```

### Compilation Errors

**Symptoms**:
- "CompileError" during startup
- "Module not found" errors
- Type system errors

**Resolution**:
```bash
# 1. Clean compilation
mix clean
mix compile --warnings-as-errors --force

# 2. If that fails, nuclear option
rm -rf _build/ deps/
mix deps.get
mix compile

# 3. Check for syntax errors
find apps -name "*.ex" -exec elixir -c {} \;

# 4. Verify all apps compile
cd apps/prismatic && mix compile
cd apps/prismatic_web && mix compile
# ... repeat for each app
```

---

## Troubleshooting

### Common Issues

**Issue**: Server won't start on port 4000
```bash
# Find process using port
lsof -i :4000

# Kill process
kill -9 <PID>

# Or change port
PORT=4001 mix phx.server
```

**Issue**: Assets not loading
```bash
# Rebuild assets
mix assets.build

# Or watch for changes
mix assets.watch
```

**Issue**: LiveView disconnects frequently
```bash
# Check WebSocket configuration
cat config/dev.exs | grep -A 5 "live_view"

# Verify signing salt is set
# Restart server to reset connections
```

**Issue**: Slow compilation
```bash
# Check for dependency cycles
mix xref graph --format stats

# Current status: 24 cycles detected ⚠️

# Clear incremental compilation cache
mix clean

# Parallel compilation
mix compile --parallel
```

### Log Analysis

**Log Locations**:
```
Development: log/dev.log
Test: log/test.log
Production: log/prod.log
Agent Activity: log/agent_activity.log
```

**Useful Commands**:
```bash
# Recent errors
grep ERROR log/dev.log | tail -n 50

# Phoenix requests
grep "\[info\] GET" log/dev.log | tail -n 20

# Agent activity
tail -f log/agent_activity.log

# Performance metrics
grep "Elixir.Phoenix.Endpoint" log/dev.log
```

### Performance Debugging

**Check Process Count**:
```elixir
# From iex
:erlang.system_info(:process_count)

# Should be <100,000 for healthy system
```

**Memory Usage**:
```elixir
# From iex
:erlang.memory()

# Check for memory leaks
:recon.proc_count(:memory, 10)
```

**Slow Queries**:
```elixir
# Enable query logging
config :prismatic, Prismatic.Repo,
  log: :info

# Slow queries will appear in logs
```

---

## Monitoring and Alerts

### Key Metrics to Monitor

**System Health**:
- CPU usage (target: <70%)
- Memory usage (target: <80%)
- Disk usage (target: <85%)

**Database**:
- Cache hit ratio (target: >95%, current: 99.97% ✅)
- Connection count (target: <80% of pool size)
- Query latency (target: p95 <100ms)

**Application**:
- Response time (target: p95 <500ms)
- Error rate (target: <1%)
- Agent coordination latency (target: <2s)

### Setting Up Alerts

**Example: High CPU Alert**:
```elixir
# In telemetry module
defmodule PrismaticWeb.Telemetry do
  def handle_event([:vm, :system_info], %{cpu: cpu}, _, _) do
    if cpu > 70 do
      Logger.warn("High CPU usage: #{cpu}%")
      # Send alert to ops team
    end
  end
end
```

---

## Maintenance Windows

### Scheduled Maintenance

**Recommended Schedule**:
- Weekly: Database vacuum and analyze
- Monthly: Dependency updates
- Quarterly: Major version updates

**Pre-Maintenance Checklist**:
- [ ] Create database backup
- [ ] Notify users (if production)
- [ ] Verify rollback plan
- [ ] Test in staging first
- [ ] Schedule during low-traffic window

**Post-Maintenance Verification**:
- [ ] Server health check
- [ ] Database connectivity
- [ ] Agent system status
- [ ] Run smoke tests
- [ ] Monitor error rates

---

## Contact and Escalation

### Support Channels

**Internal**:
- Platform Ops Team: ops@prismatic.internal
- Database Team: db@prismatic.internal
- Agent Coordination: agents@prismatic.internal

**Documentation**:
- Full Docs: .claude/KNOWLEDGE_INDEX.md
- Agent Registry: .claude/AGENT_REGISTRY.md
- Troubleshooting: TROUBLESHOOTING.md

### Escalation Path

**Level 1**: Platform Operators (routine issues)
**Level 2**: Senior Engineers (complex technical issues)
**Level 3**: Architecture Team (systemic issues)
**Level 4**: Supreme Coordinator (platform-wide coordination)

---

## Appendix

### Useful Commands Reference

```bash
# Development
mix phx.server                    # Start server
mix test                          # Run tests
mix compile --warnings-as-errors  # Clean compile
mix credo --strict               # Code quality check

# Database
mix ecto.migrate                  # Run migrations
mix ecto.rollback                 # Rollback migration
mix ecto.reset                    # Reset database (dev only)

# Assets
mix assets.build                  # Build assets
mix assets.watch                  # Watch for changes
mix assets.deploy                 # Production build

# Agents
mix agents.list                   # List all agents
mix agents.status                 # Agent system status

# Quality
mix quality.gates                 # Run quality gates
mix xref graph --format stats     # Dependency analysis
```

### Configuration Files

```
config/config.exs       - Base configuration
config/dev.exs          - Development
config/test.exs         - Testing
config/prod.exs         - Production
config/runtime.exs      - Runtime configuration
```

### Important Directories

```
apps/                   - Umbrella applications
lib/                    - Application code
test/                   - Test files
priv/                   - Private assets, migrations
config/                 - Configuration
.claude/                - Documentation and agents
```

---

**End of Operations Guide**

For additional help, see:
- QUICK_START.md (developer onboarding)
- TROUBLESHOOTING.md (detailed troubleshooting)
- DEPLOYMENT_CHECKLIST.md (production deployment)

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
