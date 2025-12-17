# HAWKEYE Operations Playbook

**Version**: 1.0.0
**Last Updated**: 2024-12-17
**On-Call Rotation**: https://oncall.hawkeye.com

## Emergency Contacts

| Role | Primary | Secondary | Escalation |
|------|---------|-----------|------------|
| On-Call Engineer | PagerDuty | +1-XXX-XXX-XXXX | Auto-escalate 15min |
| Platform Lead | @john.doe | +1-XXX-XXX-XXXX | Critical only |
| VP Engineering | @jane.smith | +1-XXX-XXX-XXXX | P0 incidents |
| Customer Success | @cs-team | cs@hawkeye.com | Customer impact |

## Incident Severity Levels

| Level | Definition | Response Time | Examples |
|-------|------------|---------------|----------|
| **P0** | Complete outage | < 5 minutes | API down, data loss |
| **P1** | Major degradation | < 15 minutes | >50% abstention, <50% success |
| **P2** | Partial degradation | < 1 hour | Single provider down |
| **P3** | Minor issue | < 4 hours | Dashboard slow |
| **P4** | Non-urgent | < 24 hours | Documentation fix |

---

## 🚨 Emergency Procedures

### System Down - P0

```bash
# 1. Verify outage
curl -I https://api.hawkeye.com/health

# 2. Check infrastructure
flyctl status --app hawkeye-prod

# 3. Rollback if recent deploy
flyctl releases --app hawkeye-prod
flyctl deploy --app hawkeye-prod --image hawkeye:last-stable

# 4. Enable maintenance mode
mix hawkeye.maintenance.enable --message "Investigating issue"

# 5. Page incident commander
pagerduty-cli incident create --priority P0
```

### High Abstention Rate - P1

When abstention rate exceeds 30%:

```bash
# 1. Check provider health
mix hawkeye.providers.health

# 2. Identify failing providers
SELECT provider, COUNT(*) as failures
FROM enrichment_logs
WHERE status = 'error'
AND created_at > NOW() - INTERVAL '1 hour'
GROUP BY provider;

# 3. Temporarily disable failing provider
mix hawkeye.provider.disable --name clearbit --duration 30m

# 4. Adjust epistemic thresholds
mix hawkeye.config.set epistemic_threshold=0.5

# 5. Monitor recovery
watch -n 5 'mix hawkeye.metrics | grep abstention_rate'
```

### Database Issues

```bash
# Connection pool exhausted
fly postgres connect -a hawkeye-db
ALTER SYSTEM SET max_connections = 200;
SELECT pg_reload_conf();

# Slow queries
SELECT pid, now() - pg_stat_activity.query_start AS duration, query
FROM pg_stat_activity
WHERE (now() - pg_stat_activity.query_start) > interval '5 minutes';

# Kill long-running query
SELECT pg_terminate_backend(PID);

# Emergency vacuum
VACUUM ANALYZE visitors;
```

---

## 📊 Monitoring Runbooks

### Daily Health Check

```bash
#!/bin/bash
# morning_health_check.sh

echo "=== HAWKEYE Daily Health Check ==="
date

echo "\n1. System Metrics"
mix hawkeye.metrics --format summary

echo "\n2. Provider Status"
mix hawkeye.providers.health

echo "\n3. Alert Summary"
mix hawkeye.alerts.summary --last 24h

echo "\n4. Database Health"
psql $DATABASE_URL -c "
  SELECT
    schemaname,
    tablename,
    pg_size_pretty(pg_total_relation_size(tablename::regclass)) as size,
    n_live_tup as live_rows,
    n_dead_tup as dead_rows,
    last_vacuum,
    last_autovacuum
  FROM pg_stat_user_tables
  ORDER BY pg_total_relation_size(tablename::regclass) DESC
  LIMIT 10;"

echo "\n5. Error Log Summary"
grep ERROR /var/log/hawkeye/error.log | tail -20

echo "\n6. Customer Impact"
mix hawkeye.customers.impact --check
```

### Performance Investigation

When investigating performance issues:

```elixir
# Connect to production console
flyctl ssh console -a hawkeye-prod
./bin/hawkeye remote

# Check Broadway pipeline
Broadway.get_producer(:visitor_pipeline)
|> GenStage.demand()

# Check GenStage flow
Flow.from_stages([EnrichmentProducer])
|> Flow.emit(:state)
|> Enum.to_list()

# Memory usage
:erlang.memory()

# Process count
length(:erlang.processes())

# Find memory hogs
:erlang.processes()
|> Enum.map(fn pid ->
  {pid, :erlang.process_info(pid, :memory)}
end)
|> Enum.sort_by(fn {_pid, {:memory, mem}} -> -mem end)
|> Enum.take(10)
```

### Alert Response Matrix

| Alert | Check | Action | Escalate If |
|-------|-------|--------|-------------|
| API Error Rate > 5% | Provider status | Disable failing provider | > 10% for 10min |
| Latency > 500ms | Database queries | Optimize/cache queries | > 1000ms for 5min |
| Abstention > 15% | Signal coverage | Adjust thresholds | > 30% for 15min |
| Provider Conflict > 30% | Recent data changes | Weight adjustments | > 50% sustained |
| Memory > 80% | Process inspection | Restart workers | > 90% or OOM |

---

## 🔧 Common Operations

### Deployment

```bash
# Standard deployment
git checkout main
git pull
mix test
mix credo --strict
fly deploy --app hawkeye-prod

# Canary deployment
fly deploy --app hawkeye-canary --strategy canary

# Rollback
fly releases --app hawkeye-prod
fly deploy --app hawkeye-prod --image hawkeye:v1.2.3
```

### Database Maintenance

```bash
# Weekly maintenance window (Sunday 2-3 AM UTC)
mix hawkeye.maintenance.announce --time "2024-01-21 02:00 UTC"

# Backup before maintenance
pg_dump $DATABASE_URL > backup_$(date +%Y%m%d_%H%M%S).sql

# Vacuum and analyze
psql $DATABASE_URL <<SQL
  VACUUM ANALYZE visitors;
  VACUUM ANALYZE enrichment_cache;
  REINDEX TABLE visitors;
SQL

# Update statistics
psql $DATABASE_URL -c "ANALYZE;"
```

### Cache Management

```bash
# Clear all caches
mix hawkeye.cache.clear --all

# Clear specific cache
mix hawkeye.cache.clear --type enrichment

# Warm cache
mix hawkeye.cache.warm --companies top-1000

# Monitor cache hit rate
mix hawkeye.metrics --filter cache_hit_rate
```

### Provider Management

```bash
# Add new provider
mix hawkeye.provider.add \
  --name newprovider \
  --api-key $NEW_PROVIDER_KEY \
  --weight 0.5

# Rotate API keys
mix hawkeye.provider.rotate-key \
  --name clearbit \
  --new-key $NEW_KEY

# Benchmark providers
mix hawkeye.provider.benchmark \
  --sample-size 100 \
  --output benchmark.csv
```

---

## 📈 Scaling Operations

### Horizontal Scaling

```yaml
# fly.toml - Scale to 5 instances
[services]
  internal_port = 4000
  protocol = "tcp"
  auto_stop_machines = false
  auto_start_machines = true
  min_machines_running = 3

[services.concurrency]
  type = "requests"
  hard_limit = 2500
  soft_limit = 2000

[[services.http_checks]]
  interval = "15s"
  timeout = "2s"
  grace_period = "5s"
  method = "GET"
  path = "/health"
```

### Load Testing

```bash
# Use k6 for load testing
k6 run --vus 100 --duration 30s loadtest.js

# Monitor during test
watch -n 1 'fly status --app hawkeye-prod'
watch -n 1 'mix hawkeye.metrics --live'

# Analyze results
k6 cloud --token $K6_TOKEN loadtest.js
```

### Capacity Planning

```sql
-- Growth projections
WITH daily_growth AS (
  SELECT
    DATE(created_at) as date,
    COUNT(*) as events,
    COUNT(DISTINCT session_id) as sessions
  FROM visitor_events
  WHERE created_at > NOW() - INTERVAL '30 days'
  GROUP BY DATE(created_at)
)
SELECT
  AVG(events) as avg_daily_events,
  AVG(sessions) as avg_daily_sessions,
  MAX(events) as peak_daily_events,
  STDDEV(events) as stddev_events
FROM daily_growth;

-- Storage growth
SELECT
  pg_size_pretty(pg_database_size('hawkeye_prod')) as db_size,
  pg_size_pretty(pg_total_relation_size('visitors')) as visitors_size,
  COUNT(*) as total_visitors
FROM visitors;
```

---

## 🔍 Debugging Procedures

### Enable Debug Mode

```elixir
# Production console
Logger.configure(level: :debug)

# Specific module
Logger.put_module_level(PrismaticVisitorIntelligence.Pipeline, :debug)

# Trace specific session
PrismaticVisitorIntelligence.Tracer.enable("sess_abc123")
```

### Common Issues

#### Issue: "High memory usage"

```elixir
# Find large ETS tables
:ets.all()
|> Enum.map(fn table ->
  {table, :ets.info(table, :memory) * :erlang.system_info(:wordsize)}
end)
|> Enum.sort_by(fn {_, size} -> -size end)
|> Enum.take(10)

# Check message queues
:erlang.processes()
|> Enum.map(fn pid ->
  {pid, Process.info(pid, :message_queue_len)}
end)
|> Enum.filter(fn {_, {:message_queue_len, len}} -> len > 100 end)
```

#### Issue: "Enrichment timeouts"

```bash
# Test provider directly
curl -H "Authorization: Bearer $API_KEY" \
  https://api.clearbit.com/v2/companies/find?domain=example.com

# Check network latency
mtr api.clearbit.com

# Bypass enrichment temporarily
mix hawkeye.config.set enrichment_enabled=false
```

#### Issue: "Database connection errors"

```sql
-- Check connections
SELECT count(*) FROM pg_stat_activity;

-- Kill idle connections
SELECT pg_terminate_backend(pid)
FROM pg_stat_activity
WHERE state = 'idle'
AND state_change < NOW() - INTERVAL '10 minutes';

-- Reset connection pool
-- From Elixir console
Supervisor.terminate_child(Hawkeye.Supervisor, Hawkeye.Repo)
Supervisor.restart_child(Hawkeye.Supervisor, Hawkeye.Repo)
```

---

## 📝 Maintenance Calendar

### Daily (Automated)
- [ ] Health check (6 AM UTC)
- [ ] Metric aggregation (Every hour)
- [ ] Log rotation (Midnight UTC)
- [ ] Cache warming (4 AM UTC)

### Weekly
- [ ] Database vacuum (Sunday 2 AM UTC)
- [ ] Provider benchmark (Monday 10 AM UTC)
- [ ] Security scan (Wednesday 3 AM UTC)
- [ ] Backup verification (Friday 5 PM UTC)

### Monthly
- [ ] Capacity review (1st Monday)
- [ ] Provider contract review (15th)
- [ ] SSL certificate check (20th)
- [ ] Disaster recovery drill (Last Friday)

### Quarterly
- [ ] Load testing (Week 1)
- [ ] Security audit (Week 2)
- [ ] Database optimization (Week 3)
- [ ] Documentation review (Week 4)

---

## 🚀 Performance Optimization

### Query Optimization

```sql
-- Find slow queries
CREATE EXTENSION IF NOT EXISTS pg_stat_statements;

SELECT
  query,
  calls,
  total_time,
  mean_time,
  min_time,
  max_time
FROM pg_stat_statements
WHERE mean_time > 100
ORDER BY mean_time DESC
LIMIT 20;

-- Add missing indexes
CREATE INDEX CONCURRENTLY idx_visitors_session_created
ON visitors(session_id, created_at DESC);

CREATE INDEX CONCURRENTLY idx_enrichment_ip_created
ON enrichment_cache(ip_address, created_at DESC)
WHERE status = 'success';
```

### Caching Strategy

```elixir
# config/prod.exs
config :hawkeye, :cache,
  enrichment: [
    ttl: :timer.hours(24),
    max_size: 10_000,
    eviction: :lru
  ],
  visitor: [
    ttl: :timer.hours(1),
    max_size: 50_000,
    eviction: :lru
  ],
  company: [
    ttl: :timer.hours(72),
    max_size: 5_000,
    eviction: :lfu
  ]
```

### Broadway Tuning

```elixir
# Optimal settings for 10K events/sec
config :hawkeye, :broadway,
  producer: [
    module: {BroadwayRabbitMQ.Producer,
      queue: "visitor_events",
      connection: [host: "localhost"],
      qos: [prefetch_count: 50]
    },
    concurrency: 4
  ],
  processors: [
    default: [
      concurrency: 20,
      min_demand: 5,
      max_demand: 10
    ]
  ],
  batchers: [
    default: [
      concurrency: 10,
      batch_size: 100,
      batch_timeout: 200
    ]
  ]
```

---

## 🔐 Security Procedures

### API Key Rotation

```bash
# Generate new key
mix hawkeye.api_key.generate --customer "acme-corp"

# Rotate with grace period
mix hawkeye.api_key.rotate \
  --customer "acme-corp" \
  --grace-period 7d

# Revoke immediately
mix hawkeye.api_key.revoke --key "old_key_xxx"
```

### Incident Response

1. **Detect** - Alert triggered or report received
2. **Contain** - Isolate affected systems
3. **Investigate** - Determine scope and impact
4. **Eradicate** - Remove threat/fix vulnerability
5. **Recover** - Restore normal operations
6. **Lessons** - Post-mortem within 48 hours

### Compliance Audits

```bash
# GDPR compliance check
mix hawkeye.compliance.audit --type gdpr

# Export audit logs
mix hawkeye.audit.export \
  --from "2024-01-01" \
  --to "2024-01-31" \
  --format csv

# Data retention enforcement
mix hawkeye.retention.enforce --dry-run
mix hawkeye.retention.enforce --execute
```

---

## 📚 Useful Commands Reference

```bash
# System
flyctl ssh console -a hawkeye-prod    # SSH into production
./bin/hawkeye remote                   # Remote console
mix hawkeye.info                       # System information

# Metrics
mix hawkeye.metrics                    # Current metrics
mix hawkeye.metrics --live             # Live metrics
mix hawkeye.metrics.export             # Export to Prometheus

# Providers
mix hawkeye.providers.health           # Provider status
mix hawkeye.provider.disable clearbit  # Disable provider
mix hawkeye.provider.benchmark         # Benchmark all

# Database
mix ecto.migrate                       # Run migrations
mix ecto.rollback                      # Rollback migration
mix hawkeye.db.analyze                 # Analyze queries

# Cache
mix hawkeye.cache.stats                # Cache statistics
mix hawkeye.cache.clear --all          # Clear all caches
mix hawkeye.cache.warm                 # Warm cache

# Debugging
mix hawkeye.trace sess_123             # Trace session
mix hawkeye.debug.enable               # Enable debug mode
mix hawkeye.logs --tail 100            # Tail logs

# Maintenance
mix hawkeye.maintenance.enable         # Enable maintenance
mix hawkeye.maintenance.disable        # Disable maintenance
mix hawkeye.health                     # Health check
```

---

*Remember: When in doubt, check the metrics and abstention rate first. The system is designed to fail safely through epistemic abstention.*

**Last Review**: 2024-12-17
**Next Review**: 2025-01-17