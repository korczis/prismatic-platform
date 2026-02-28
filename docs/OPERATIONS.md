# Prismatic Platform Operations Guide

**Version**: 1.0.0
**Date**: 2025-12-28
**Emergency Contact**: Platform Team
**Status**: CRITICAL OPERATIONS MANUAL

## Emergency Procedures

### 🚨 CRITICAL: Production Down

**Immediate Actions** (Execute in order):

1. **Check Platform Status**:
   ```bash
   # Basic health check
   curl -f https://prismatic-prod.fly.dev/health || echo "MAIN DOWN"
   curl -f https://prismatic-staging.fly.dev/health || echo "STAGING DOWN"

   # Check external dependencies
   curl -f https://your-meilisearch-instance/health || echo "SEARCH DOWN"
   redis-cli -u $REDIS_URL ping || echo "CACHE DOWN"
   psql $DATABASE_URL -c "SELECT 1;" || echo "DATABASE DOWN"
   ```

2. **Check Fly.io Status**:
   ```bash
   fly status --app prismatic
   fly logs --app prismatic | tail -50
   ```

3. **Emergency Rollback** (if recent deployment):
   ```bash
   fly releases list --app prismatic
   fly rollback --app prismatic # Rolls back to previous release
   ```

4. **Scale Up** (if resource exhaustion):
   ```bash
   fly scale count 3 --app prismatic  # Scale to 3 instances
   fly scale memory 2048 --app prismatic  # Increase to 2GB RAM
   ```

### 🔄 Application Won't Start

**Symptoms**:
- Fly instances show "crashed" status
- Health check failures
- 502/503 errors

**Diagnosis Steps**:
```bash
# Check startup logs
fly logs --app prismatic | grep -E "(error|Error|ERROR|failed|Failed)"

# Common startup failures to look for:
grep -E "(FeatureFlags|Phoenix.PubSub|Database|Redis|Meilisearch)" logs.txt
```

**Common Causes & Solutions**:

1. **Database Connection Issues**:
   ```bash
   # Verify DATABASE_URL is correct
   fly secrets list --app prismatic | grep DATABASE_URL

   # Test connection manually
   psql $DATABASE_URL -c "SELECT version();"

   # Fix: Update database URL if incorrect
   fly secrets set DATABASE_URL="postgresql://..." --app prismatic
   ```

2. **Redis Connection Issues**:
   ```bash
   # Test Redis connectivity
   redis-cli -u $REDIS_URL ping

   # Fix: Update Redis URL
   fly secrets set REDIS_URL="redis://..." --app prismatic
   ```

3. **Memory/Resource Exhaustion**:
   ```bash
   # Check resource usage
   fly machine list --app prismatic

   # Scale up resources
   fly scale memory 2048 --app prismatic
   fly scale count 2 --app prismatic
   ```

4. **Missing Environment Variables**:
   ```bash
   # Check all secrets are set
   fly secrets list --app prismatic

   # Required secrets (22+ total):
   # DATABASE_URL, REDIS_URL, SECRET_KEY_BASE, MCP_TOKEN
   # OPENAI_API_KEY, MEILISEARCH_URL, etc.
   ```

### 🔍 Slow Performance

**Diagnosis Commands**:
```bash
# Check response times
curl -w "Time: %{time_total}s\n" -o /dev/null https://prismatic-prod.fly.dev/health

# Check database performance
psql $DATABASE_URL -c "
  SELECT query, calls, mean_time, stddev_time
  FROM pg_stat_statements
  ORDER BY mean_time DESC
  LIMIT 10;"

# Check Redis performance
redis-cli -u $REDIS_URL --latency-history -i 1

# Check instance metrics
fly machine list --app prismatic
fly logs --app prismatic | grep -E "(slow|timeout|memory)"
```

**Performance Fixes**:
1. **Database Optimization**:
   ```bash
   # Run ANALYZE to update statistics
   psql $DATABASE_URL -c "ANALYZE;"

   # Check for missing indexes
   # Review slow queries and add indexes as needed
   ```

2. **Cache Warming**:
   ```elixir
   # Connect to production console
   fly ssh console --app prismatic

   # In IEx console:
   Prismatic.Cache.warm_startup_cache()
   ```

3. **Scale Resources**:
   ```bash
   fly scale memory 2048 --app prismatic
   fly scale count 3 --app prismatic  # Add more instances
   ```

### 🗄️ Database Issues

**Backup Verification**:
```bash
# Check latest backup (Daily automatic backups via Fly.io)
fly postgres backup list --app prismatic-db

# Manual backup
pg_dump $DATABASE_URL | gzip > backup-$(date +%Y%m%d-%H%M).sql.gz
```

**Migration Problems**:
```bash
# Check migration status
fly ssh console --app prismatic -C "cd /app && mix ecto.migrations"

# Rollback migration (if safe)
fly ssh console --app prismatic -C "cd /app && mix ecto.rollback --step 1"

# Run specific migration
fly ssh console --app prismatic -C "cd /app && mix ecto.migrate"
```

**Connection Pool Issues**:
```bash
# Check connection count
psql $DATABASE_URL -c "
  SELECT count(*), state
  FROM pg_stat_activity
  GROUP BY state;"

# Kill hanging connections (CAREFUL!)
psql $DATABASE_URL -c "
  SELECT pg_terminate_backend(pid)
  FROM pg_stat_activity
  WHERE state = 'idle in transaction'
  AND query_start < now() - interval '5 minutes';"
```

## Production Deployment

### Pre-Deployment Checklist

**Required Verifications**:
- [ ] All tests pass: `mix test`
- [ ] Quality gates pass: `mix quality.gates`
- [ ] Compilation clean: `mix compile --warnings-as-errors`
- [ ] Database migrations safe: Review migration files
- [ ] Environment variables current: Check `fly secrets list`
- [ ] External services healthy: Redis, Meilisearch, external APIs

### Standard Deployment Process

**Step 1: Staging Deployment**
```bash
# Deploy to staging first
git checkout develop
git pull origin develop

# Deploy to staging (automatic via CI/CD)
# Verify at https://prismatic-staging.fly.dev

# Run staging verification
curl https://prismatic-staging.fly.dev/health/deep
curl https://prismatic-staging.fly.dev/health/agents
```

**Step 2: Production Deployment**
```bash
# Merge to main (triggers production deployment)
git checkout main
git pull origin main
git merge develop
git push origin main

# Monitor deployment
fly logs --app prismatic

# Verify deployment
curl https://prismatic-prod.fly.dev/health/deep
```

**Step 3: Post-Deployment Verification**
```bash
# Health checks (all must return 200)
curl -f https://prismatic-prod.fly.dev/health
curl -f https://prismatic-prod.fly.dev/health/deep
curl -f https://prismatic-prod.fly.dev/health/storage
curl -f https://prismatic-prod.fly.dev/health/agents

# Performance verification
curl -w "Response time: %{time_total}s\n" https://prismatic-prod.fly.dev/

# Database migration check
fly ssh console --app prismatic -C "mix ecto.migrations"
```

### Manual Deployment (Emergency Only)

```bash
# Build and deploy directly
fly deploy --app prismatic

# With specific image
fly deploy --app prismatic --image prismatic:latest

# Skip health checks (DANGEROUS)
fly deploy --app prismatic --skip-health-checks
```

### Rollback Procedures

**Automatic Rollback** (Recommended):
```bash
# List recent releases
fly releases list --app prismatic

# Rollback to previous version
fly rollback --app prismatic

# Rollback to specific version
fly rollback v42 --app prismatic
```

**Manual Rollback** (If automatic fails):
```bash
# Deploy specific git commit
git checkout KNOWN_GOOD_COMMIT
fly deploy --app prismatic --image-label stable
```

## Environment Management

### Environment Variables

**Critical Secrets** (22+ total):

```bash
# Core application
SECRET_KEY_BASE=<64-char-hex>        # Phoenix session encryption
DATABASE_URL=postgresql://...        # Primary database
REDIS_URL=redis://...               # Cache and sessions
MCP_TOKEN=<uuid>                    # Inter-instance coordination

# Search and storage
MEILISEARCH_URL=https://...         # Search service
MEILISEARCH_KEY=<api-key>          # Search API key

# AI/LLM providers
OPENAI_API_KEY=sk-...              # OpenAI API access
ANTHROPIC_API_KEY=sk-ant-...       # Claude API access

# OSINT providers (50+ keys)
VIRUSTOTAL_API_KEY=...
SHODAN_API_KEY=...
HIBP_API_KEY=...
# ... many more OSINT provider keys

# External services
MAXMIND_LICENSE_KEY=...            # GeoIP data
IP_API_KEY=...                     # IP enrichment

# Infrastructure
FLY_API_TOKEN=...                  # Fly.io management
SENTRY_DSN=...                     # Error tracking
```

**Setting Secrets**:
```bash
# Set individual secret
fly secrets set OPENAI_API_KEY="sk-..." --app prismatic

# Set multiple secrets from file
fly secrets set --from-file .env.production --app prismatic

# Import from staging
fly secrets list --app prismatic-staging | \
  sed 's/prismatic-staging/prismatic/g' | \
  fly secrets set --app prismatic
```

**Rotating Secrets**:
```bash
# Rotate API keys (example with OpenAI)
# 1. Generate new key in OpenAI dashboard
# 2. Update in Fly.io
fly secrets set OPENAI_API_KEY="sk-new-key..." --app prismatic

# 3. Restart application to pick up new key
fly machine restart --app prismatic

# 4. Verify new key works
curl https://prismatic-prod.fly.dev/health/deep
```

### Configuration Management

**Runtime Configuration** (`config/runtime.exs`):
- 442 lines of production-specific config
- Database pool size: 15-20 connections
- Phoenix endpoint configuration
- External service URLs and timeouts

**Feature Flags**:
```elixir
# Check feature flag status in production
fly ssh console --app prismatic

# In IEx:
Prismatic.FeatureFlags.enabled?(:hawkeye_mode)
Prismatic.FeatureFlags.enabled?(:trinity_enabled)
Prismatic.FeatureFlags.enabled?(:dashboard_mode)

# Enable/disable features
Prismatic.FeatureFlags.enable(:new_feature)
Prismatic.FeatureFlags.disable(:experimental_feature)
```

## Backup and Recovery

### Database Backup

**Automated Backups**:
- Fly.io PostgreSQL automatic daily backups
- Point-in-time recovery available for 7 days
- Cross-region backup replication

**Manual Backup**:
```bash
# Full database backup
pg_dump $DATABASE_URL | gzip > prismatic-backup-$(date +%Y%m%d-%H%M).sql.gz

# Schema-only backup
pg_dump --schema-only $DATABASE_URL > prismatic-schema.sql

# Data-only backup
pg_dump --data-only $DATABASE_URL | gzip > prismatic-data.sql.gz

# Specific tables
pg_dump --table=critical_table $DATABASE_URL > critical_table.sql
```

**Backup Verification**:
```bash
# Test restore to temporary database
createdb test_restore
gunzip -c backup.sql.gz | psql test_restore
psql test_restore -c "SELECT count(*) FROM critical_table;"
dropdb test_restore
```

### System Recovery

**Full System Recovery** (From complete failure):

1. **Prepare New Environment**:
   ```bash
   # Create new Fly.io app
   fly apps create prismatic-recovery

   # Set all environment variables
   fly secrets set --from-file .env.production --app prismatic-recovery
   ```

2. **Restore Database**:
   ```bash
   # Create new PostgreSQL instance
   fly postgres create --name prismatic-db-recovery

   # Restore from backup
   fly postgres attach --app prismatic-recovery prismatic-db-recovery
   gunzip -c latest-backup.sql.gz | psql $RESTORED_DATABASE_URL
   ```

3. **Deploy Application**:
   ```bash
   # Deploy to recovery environment
   fly deploy --app prismatic-recovery

   # Verify health
   curl https://prismatic-recovery.fly.dev/health/deep
   ```

4. **Cut Over Traffic**:
   ```bash
   # Update DNS to point to recovery instance
   # Or use Fly.io load balancer configuration
   ```

**Partial Recovery** (Specific service failure):

1. **OSINT Sources Recovery**:
   ```bash
   # Re-initialize OSINT sources (27K+ sources)
   fly ssh console --app prismatic

   # In IEx:
   Prismatic.OSINT.SourcesInitializer.reinitialize()
   ```

2. **Cache Recovery**:
   ```bash
   # Clear and warm cache
   redis-cli -u $REDIS_URL flushall

   # In IEx:
   Prismatic.Cache.warm_startup_cache()
   ```

3. **Agent System Recovery**:
   ```bash
   # Restart agent supervisors
   # In IEx:
   Supervisor.restart_child(Prismatic.Supervisor, Prismatic.Agents.Supervisor)
   ```

## Monitoring and Alerting

### Health Endpoints

**Available Health Checks**:
```bash
# Basic application health
GET /health
# Returns: {"status": "ok", "timestamp": "2025-12-28T..."}

# Deep health check (all dependencies)
GET /health/deep
# Checks: database, Redis, Meilisearch, external APIs

# Storage adapters health
GET /health/storage
# Tests: ETS, PostgreSQL, Redis, Meilisearch, KuzuDB

# Agent system health
GET /health/agents
# Checks: agent registry, active agents, coordination

# MCP server health
GET /health/mcp
# Tests: MCP connection pool, tool availability
```

**Health Check Integration**:
```bash
# Automated monitoring (set up external service)
# Check every 30 seconds:
curl -f https://prismatic-prod.fly.dev/health || alert_team

# Deep check every 5 minutes:
curl -f https://prismatic-prod.fly.dev/health/deep || alert_team
```

### System Metrics

**Key Metrics to Monitor**:

1. **Performance Metrics**:
   - Response time: < 100ms for health checks
   - Database query time: < 100ms average
   - Redis operations: < 10ms average
   - Memory usage: < 80% of allocated

2. **Business Metrics**:
   - OSINT investigation completion rate
   - Agent task success rate
   - User session duration
   - API request volume

3. **Infrastructure Metrics**:
   - Database connection pool utilization
   - Redis hit/miss ratio
   - Fly.io instance health
   - External API response times

**Metrics Collection**:
```elixir
# Custom metrics in production console
# Connect via: fly ssh console --app prismatic

# Check database performance
{:ok, result} = Ecto.Adapters.SQL.query(Prismatic.Repo, "
  SELECT schemaname,tablename,n_tup_ins,n_tup_upd,n_tup_del
  FROM pg_stat_user_tables;")

# Check Redis statistics
{:ok, stats} = Redix.command(:redix, ["INFO", "stats"])

# Check agent performance
agent_stats = Prismatic.Agents.get_performance_stats()
```

### Log Analysis

**Log Locations**:
```bash
# Application logs
fly logs --app prismatic

# Database logs (if accessible)
fly postgres logs --app prismatic-db

# System logs
fly logs --app prismatic | grep -E "(error|Error|ERROR|warning|Warning)"
```

**Critical Log Patterns**:
```bash
# Supervision tree failures
grep -E "(child.*terminated|supervisor.*failed)" logs.txt

# Database issues
grep -E "(timeout|connection.*failed|deadlock)" logs.txt

# Memory issues
grep -E "(out of memory|OOM|memory.*exceeded)" logs.txt

# External API failures
grep -E "(timeout.*api|api.*failed|rate.*limit)" logs.txt
```

## Troubleshooting

### Performance Debugging

**Database Performance**:
```sql
-- Active queries
SELECT pid, now() - pg_stat_activity.query_start AS duration, query
FROM pg_stat_activity
WHERE (now() - pg_stat_activity.query_start) > interval '1 minutes';

-- Slow queries (requires pg_stat_statements)
SELECT query, calls, total_time, mean_time, stddev_time, rows
FROM pg_stat_statements
ORDER BY mean_time DESC
LIMIT 10;

-- Table sizes
SELECT schemaname,tablename,pg_size_pretty(size) as size_pretty
FROM (
  SELECT schemaname,tablename,pg_total_relation_size(schemaname||'.'||tablename) as size
  FROM pg_tables WHERE schemaname NOT IN ('information_schema','pg_catalog')
) as sizes
ORDER BY size DESC;
```

**Memory Analysis**:
```bash
# Check Erlang memory usage
fly ssh console --app prismatic

# In IEx:
:erlang.memory()
:observer.start()  # If observer available

# Check process memory
Process.list()
|> Enum.map(&{&1, :erlang.process_info(&1, :memory)})
|> Enum.sort_by(fn {_pid, {:memory, mem}} -> mem end, :desc)
|> Enum.take(10)
```

**Network Debugging**:
```bash
# Test external API connectivity
curl -w "Time: %{time_total}s\n" https://api.openai.com/v1/models

# Test internal service connectivity
curl -f http://localhost:4000/health
curl -f http://localhost:7700/health  # Meilisearch if local

# Check DNS resolution
nslookup prismatic-prod.fly.dev
```

### Common Issues & Solutions

**Issue: 502 Bad Gateway**
```bash
# Cause: Application not responding
# Solution 1: Check if app is running
fly status --app prismatic

# Solution 2: Restart application
fly machine restart --app prismatic

# Solution 3: Check startup logs
fly logs --app prismatic | tail -50
```

**Issue: Database Connection Pool Exhausted**
```sql
-- Check active connections
SELECT count(*), state FROM pg_stat_activity GROUP BY state;

-- Kill idle connections
SELECT pg_terminate_backend(pid)
FROM pg_stat_activity
WHERE state = 'idle' AND query_start < now() - interval '10 minutes';
```

**Issue: Redis Connection Issues**
```bash
# Test Redis connectivity
redis-cli -u $REDIS_URL ping

# Check Redis memory usage
redis-cli -u $REDIS_URL info memory

# Clear Redis if needed (CAREFUL!)
redis-cli -u $REDIS_URL flushdb
```

**Issue: MCP Server Unresponsive**
```bash
# Check MCP connection pool
# In production console:
Prismatic.MCP.ConnectionPool.status()

# Restart MCP supervisor
Supervisor.restart_child(Prismatic.Supervisor, Prismatic.MCP.Supervisor)
```

**Issue: OSINT Sources Not Loading**
```bash
# Check Meilisearch connectivity
curl $MEILISEARCH_URL/health

# Re-initialize sources
# In production console:
Prismatic.OSINT.SourcesInitializer.reinitialize()
```

## Security Operations

### Security Monitoring

**Security Events to Monitor**:
- Failed authentication attempts
- Unusual API usage patterns
- Database injection attempts
- Rate limit violations
- Token blacklist additions

**Security Response**:
```bash
# Block IP address (via rate limiter)
# In production console:
PrismaticWeb.Security.AuthRateLimiter.block_ip("192.168.1.1")

# Revoke user tokens
PrismaticWeb.Auth.TokenBlacklist.blacklist_user(user_id)

# Emergency: Block all traffic to specific endpoint
# Update Phoenix router to return 503 for specific routes
```

### Incident Response

**Security Incident Process**:

1. **Immediate Response**:
   - Assess impact and scope
   - Block malicious traffic if identified
   - Preserve logs for forensic analysis

2. **Investigation**:
   - Review access logs
   - Check database audit trails
   - Analyze network traffic patterns

3. **Recovery**:
   - Rotate compromised credentials
   - Apply security patches
   - Update monitoring rules

4. **Post-Incident**:
   - Document incident response
   - Update security procedures
   - Implement additional monitoring

### Credential Rotation

**Emergency Credential Rotation**:
```bash
# 1. Generate new SECRET_KEY_BASE
SECRET_KEY_BASE=$(openssl rand -hex 64)
fly secrets set SECRET_KEY_BASE="$SECRET_KEY_BASE" --app prismatic

# 2. Rotate database password (coordinate with Fly.io)
# 3. Rotate API keys (per provider documentation)
# 4. Restart application
fly machine restart --app prismatic

# 5. Verify all services operational
curl https://prismatic-prod.fly.dev/health/deep
```

## Contact Information

### Escalation Process

**Level 1: Self-Service** (Use this guide)
- Check health endpoints
- Review logs for obvious errors
- Attempt basic troubleshooting

**Level 2: Platform Team**
- For issues not covered in this guide
- Complex debugging scenarios
- Architecture changes needed

**Level 3: Emergency** (Production down > 15 minutes)
- Critical system failures
- Data loss scenarios
- Security incidents

### Useful Resources

- **Platform Documentation**: `docs/ARCHITECTURE.md`
- **Agent Registry**: `.claude/AGENT_REGISTRY.md`
- **Command Reference**: `.claude/COMMAND_REGISTRY.md`
- **Knowledge Index**: `.claude/KNOWLEDGE_INDEX.md`
- **Fly.io Documentation**: https://fly.io/docs
- **Phoenix Guides**: https://hexdocs.pm/phoenix

---

**Document Status**: CRITICAL OPERATIONS MANUAL
**Last Updated**: 2025-12-28
**Next Review**: Weekly during incidents, monthly during stable operation
**Authority**: Platform Operations Team

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
