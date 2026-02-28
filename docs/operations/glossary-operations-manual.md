# Glossary Operations Manual

**Version**: 1.0.0
**Created**: February 22, 2026
**Target Audience**: Operations Team, Platform Engineers
**System**: Prismatic Platform Glossary (Meilisearch)

This manual provides day-to-day operational procedures for the Prismatic Platform glossary system running on Meilisearch.

## Quick Reference

### Emergency Commands

```bash
# System health check
iex> GlossaryIndexer.health_check()

# Force reindex (data corruption)
iex> GlossaryIndexer.load_all_terms(force_reload: true)

# Clear cache (performance issues)
iex> GlossaryIndexer.clear_cache()

# System diagnostics
iex> GlossaryIndexer.system_diagnostic()
```

### Health Status Indicators

| Status | Color | Action Required |
|--------|--------|----------------|
| `:healthy` | 🟢 | None |
| `:degraded` | 🟡 | Monitor closely, investigate |
| `:unhealthy` | 🔴 | Immediate action required |
| `:critical` | 🚨 | Emergency response |

## Daily Operations

### Morning Health Check (10 minutes)

**Every morning at 9:00 AM**:

1. **System Status Check**:
```elixir
iex> health = GlossaryIndexer.health_check()
iex> IO.inspect(health, label: "Health Status")
```

Expected response:
```elixir
{:ok, %{
  status: :healthy,
  checks: %{
    meilisearch_connection: :ok,
    index_exists: :ok,
    data_integrity: :ok,
    response_time_ms: 42
  },
  timestamp: ~U[2026-02-22 08:00:00Z]
}}
```

2. **Performance Statistics**:
```elixir
iex> stats = GlossaryIndexer.get_stats()
iex> cache_ratio = stats.stats.cache_hit_ratio
iex> searches = stats.stats.total_searches
iex> IO.puts("Cache hit ratio: #{Float.round(cache_ratio * 100, 1)}%")
iex> IO.puts("Total searches: #{searches}")
```

Expected metrics:
- Cache hit ratio: >80%
- Response time: <50ms
- No indexing errors in last 24h

3. **Log Review**:
```bash
# Check for errors in last 24 hours
grep "Glossary.*error" /var/log/prismatic/*.log | tail -10

# Check performance warnings
grep "Glossary.*slow" /var/log/prismatic/*.log | tail -5
```

### Performance Monitoring (Throughout Day)

**Real-time monitoring dashboard**:
```elixir
# Get live performance metrics
iex> metrics = GlossaryIndexer.get_performance_metrics(minutes: 60)
iex> current_health = metrics.metrics.health_status.current
iex> search_volume = length(metrics.metrics.search_requests)
iex> IO.puts("Health: #{current_health}, Searches/hour: #{search_volume}")
```

**Performance thresholds**:
- Search response time: <100ms (P95)
- Cache hit ratio: >75%
- Error rate: <2%
- Memory usage: <50MB

### End-of-Day Report (15 minutes)

**Daily summary at 6:00 PM**:

1. **Generate Daily Report**:
```elixir
defmodule DailyReport do
  def generate() do
    stats = GlossaryIndexer.get_stats()
    analytics = GlossaryIndexer.get_dashboard_analytics()

    %{
      date: Date.utc_today(),
      health_status: stats.stats.health_status,
      total_searches: stats.stats.total_searches,
      cache_efficiency: stats.stats.cache_hit_ratio,
      avg_response_time: analytics.performance.avg_search_time_ms,
      total_terms: analytics.overview.total_terms,
      issues: check_issues()
    }
  end

  defp check_issues() do
    []
    |> add_issue_if(fn -> check_response_time() > 100 end, "Slow response times")
    |> add_issue_if(fn -> check_cache_ratio() < 0.75 end, "Low cache efficiency")
    |> add_issue_if(fn -> check_error_rate() > 0.02 end, "High error rate")
  end
end

# Generate and save report
iex> report = DailyReport.generate()
iex> IO.inspect(report, label: "Daily Report")
```

2. **Archive Metrics**:
```bash
# Save daily metrics to archive
curl -s localhost:4000/api/internal/glossary/metrics > /var/log/glossary/metrics-$(date +%Y%m%d).json
```

## Weekly Operations

### Weekly Maintenance (30 minutes)

**Every Monday at 10:00 AM**:

1. **Full System Diagnostic**:
```elixir
iex> {:ok, diagnostic} = GlossaryIndexer.system_diagnostic()
iex> IO.inspect(diagnostic, label: "System Diagnostic")
```

Review diagnostic recommendations and act on them.

2. **Index Optimization**:
```elixir
# Check index fragmentation and optimize if needed
iex> {:ok, adapter} = GlossaryIndexer.get_adapter()
iex> {:ok, stats} = PrismaticStorageMeilisearch.get_stats(adapter)
iex> IO.inspect(stats, label: "Index Stats")

# Force reindex if fragmentation > 30%
iex> if stats.fragmentation > 0.3 do
  GlossaryIndexer.load_all_terms(force_reload: true, batch_size: 25)
end
```

3. **Cache Analysis**:
```elixir
# Analyze cache patterns
iex> cache_info = :ets.info(:glossary_cache)
iex> memory_mb = (cache_info[:memory] * 8) / (1024 * 1024)
iex> IO.puts("Cache memory: #{Float.round(memory_mb, 2)}MB")
iex> IO.puts("Cache entries: #{cache_info[:size]}")

# Clear cache if memory > 20MB
iex> if memory_mb > 20 do
  GlossaryIndexer.clear_cache()
  IO.puts("Cache cleared due to high memory usage")
end
```

4. **Performance Trend Analysis**:
```bash
# Analyze weekly trends
awk '/"avg_search_time_ms":/ {print $2}' /var/log/glossary/metrics-*.json | \
  sort -n | \
  awk '{sum+=$1; count++} END {print "Avg response time: " sum/count "ms"}'
```

### Weekly Backup (15 minutes)

**Every Sunday at 2:00 AM (automated)**:

```bash
#!/bin/bash
# scripts/weekly-glossary-backup.sh

DATE=$(date +%Y%m%d)
BACKUP_DIR="/backup/glossary"

echo "Starting weekly glossary backup..."

# 1. Backup source files (primary data source)
cd /app/sites/promo/content/glossary
tar -czf "${BACKUP_DIR}/glossary-source-${DATE}.tar.gz" *.md

# 2. Backup Meilisearch index
curl -X POST 'http://localhost:7700/dumps' \
  -H 'Authorization: Bearer YOUR_API_KEY' \
  -o "${BACKUP_DIR}/glossary-index-${DATE}.dump"

# 3. Backup configuration
cp /app/config/meilisearch.exs "${BACKUP_DIR}/config-${DATE}.exs"

# 4. Verify backups
if [ -f "${BACKUP_DIR}/glossary-source-${DATE}.tar.gz" ]; then
  echo "✅ Source backup created"
else
  echo "❌ Source backup failed"
  exit 1
fi

# 5. Cleanup old backups (keep 4 weeks)
find "${BACKUP_DIR}" -name "glossary-*" -mtime +28 -delete

echo "Weekly backup completed successfully"
```

## Monthly Operations

### Monthly Review (2 hours)

**First Monday of each month**:

1. **Capacity Planning**:
```elixir
# Generate monthly capacity report
defmodule CapacityReport do
  def generate_monthly() do
    stats = GlossaryIndexer.get_stats()

    %{
      month: Date.beginning_of_month(Date.utc_today()),
      metrics: %{
        total_terms: get_term_growth(),
        search_volume: get_search_growth(),
        cache_usage: get_cache_growth(),
        response_times: get_response_time_trends(),
        error_rates: get_error_trends()
      },
      recommendations: generate_capacity_recommendations(),
      scaling_needed: assess_scaling_needs()
    }
  end
end

iex> report = CapacityReport.generate_monthly()
iex> IO.inspect(report, label: "Monthly Capacity Report")
```

2. **Performance Optimization**:
```elixir
# Analyze query patterns and optimize
defmodule QueryAnalyzer do
  def analyze_monthly_patterns() do
    # This would integrate with your logging system
    %{
      top_queries: get_most_frequent_queries(),
      slow_queries: get_slowest_queries(),
      failed_queries: get_failed_queries(),
      optimization_opportunities: identify_optimizations()
    }
  end
end
```

3. **Index Maintenance**:
```elixir
# Monthly full reindex and optimization
iex> Logger.info("Starting monthly index maintenance...")
iex> GlossaryIndexer.clear_cache()
iex> {:ok, result} = GlossaryIndexer.load_all_terms(
  force_reload: true,
  batch_size: 25,
  parallel_batches: 2
)
iex> IO.inspect(result, label: "Reindex Results")
```

### Security Review (1 hour)

**Monthly security check**:

1. **Access Pattern Analysis**:
```bash
# Review search patterns for potential abuse
grep "glossary.*search" /var/log/nginx/access.log | \
  awk '{print $1}' | sort | uniq -c | sort -nr | head -20
```

2. **Input Validation Review**:
```elixir
# Test input validation
test_inputs = [
  "'; DROP TABLE users; --",  # SQL injection attempt
  "<script>alert('xss')</script>",  # XSS attempt
  String.duplicate("a", 1000),  # Length attack
  "../../etc/passwd",  # Path traversal attempt
]

Enum.each(test_inputs, fn input ->
  case GlossaryContext.search_glossary_terms(input) do
    [] -> IO.puts("✅ Input properly handled: #{String.slice(input, 0, 20)}")
    _results -> IO.puts("⚠️  Input returned results: #{String.slice(input, 0, 20)}")
  end
end)
```

3. **Rate Limiting Verification**:
```elixir
# Test rate limiting (if implemented)
# Rapid-fire 100 requests to test limits
```

## Incident Response

### Incident Classification

| Severity | Response Time | Description | Examples |
|----------|---------------|-------------|-----------|
| **P1 - Critical** | 5 minutes | Complete system failure | No search results, 500 errors |
| **P2 - High** | 30 minutes | Major degradation | >50% slower, partial failures |
| **P3 - Medium** | 4 hours | Minor issues | Cache inefficiency, slow queries |
| **P4 - Low** | 24 hours | Cosmetic or future issues | UI improvements, optimization opportunities |

### P1 Critical Response

**Complete system failure**:

1. **Immediate Response** (0-5 minutes):
```bash
# Check if Meilisearch is running
systemctl status meilisearch

# Check disk space
df -h /var/lib/meilisearch

# Check memory usage
free -h
```

2. **Emergency Fallback** (5-15 minutes):
```elixir
# Enable emergency mode in GlossaryContext
defmodule GlossaryContext do
  def list_glossary_terms(_opts) do
    # Return static emergency list
    [
      %{id: "emergency", title: "System Maintenance",
        description: "Glossary temporarily unavailable. Please try again later."}
    ]
  end

  def search_glossary_terms(_query) do
    list_glossary_terms([])
  end
end
```

3. **Root Cause Analysis** (15-30 minutes):
```elixir
# System diagnostic
iex> GlossaryIndexer.system_diagnostic()

# Check recent changes
git log --oneline --since="24 hours ago" -- apps/prismatic*/lib/**/*glossary*

# Review error logs
grep -A 5 -B 5 "ERROR.*Glossary" /var/log/prismatic/*.log | tail -50
```

4. **Recovery** (30-60 minutes):
```bash
# If Meilisearch service issue
systemctl restart meilisearch
sleep 10

# If data corruption
iex> GlossaryIndexer.load_all_terms(force_reload: true, batch_size: 10)

# If memory issue
systemctl restart prismatic-app
```

### P2 High Priority Response

**Major performance degradation**:

1. **Assessment** (0-10 minutes):
```elixir
iex> stats = GlossaryIndexer.get_stats()
iex> health = GlossaryIndexer.health_check()
iex> IO.puts("Response time: #{health.checks.response_time_ms}ms")
iex> IO.puts("Cache ratio: #{Float.round(stats.stats.cache_hit_ratio * 100, 1)}%")
```

2. **Quick Fixes** (10-30 minutes):
```elixir
# Clear cache if low hit ratio
iex> if stats.stats.cache_hit_ratio < 0.5 do
  GlossaryIndexer.clear_cache()
  IO.puts("Cache cleared")
end

# Check memory pressure
iex> memory_info = :erlang.memory()
iex> if memory_info[:total] > 100_000_000 do  # >100MB
  :erlang.garbage_collect()
  IO.puts("Garbage collection forced")
end
```

3. **Investigation**:
```bash
# Check recent deployment
git log --oneline -10

# Check system resources
htop -p $(pgrep beam.smp)

# Check Meilisearch logs
journalctl -u meilisearch --since "1 hour ago"
```

### Common Issues and Solutions

#### Issue: "No search results returned"

**Symptoms**: All searches return empty arrays
**Diagnosis**:
```elixir
iex> GlossaryIndexer.count()
{:ok, 0}  # Index is empty
```
**Solution**:
```elixir
iex> GlossaryIndexer.load_all_terms(force_reload: true)
```

#### Issue: "Search is very slow"

**Symptoms**: Searches taking >500ms
**Diagnosis**:
```elixir
iex> GlossaryIndexer.get_stats()
%{stats: %{cache_hit_ratio: 0.1}}  # Low cache efficiency
```
**Solution**:
```elixir
iex> GlossaryIndexer.clear_cache()
# Test search to warm cache
iex> GlossaryContext.search_glossary_terms("test")
```

#### Issue: "Memory usage growing unbounded"

**Symptoms**: Erlang VM using excessive memory
**Diagnosis**:
```elixir
iex> :ets.info(:glossary_cache, :memory)
5_000_000  # 40MB cache (too large)
```
**Solution**:
```elixir
iex> GlossaryIndexer.clear_cache()
# Consider reducing cache TTL in config
```

## Monitoring and Alerting

### Key Metrics to Monitor

1. **Search Response Time**:
   - Target: P95 < 100ms
   - Critical: P95 > 500ms
   - Alert: P95 > 200ms for 5 minutes

2. **Cache Hit Ratio**:
   - Target: >80%
   - Warning: <70%
   - Critical: <50%

3. **Error Rate**:
   - Target: <1%
   - Warning: >2%
   - Critical: >5%

4. **Index Health**:
   - Monitor: Health check status
   - Alert: Status != :healthy for >5 minutes

### Alerting Rules (Prometheus/Grafana)

```yaml
# prometheus-alerts.yml
groups:
- name: glossary
  rules:
  - alert: GlossaryHighLatency
    expr: histogram_quantile(0.95, glossary_search_duration_seconds) > 0.5
    for: 5m
    labels:
      severity: warning
    annotations:
      summary: "Glossary search latency is high"
      description: "P95 latency is {{ $value }}s"

  - alert: GlossaryLowCacheHitRatio
    expr: glossary_cache_hit_ratio < 0.7
    for: 10m
    labels:
      severity: warning
    annotations:
      summary: "Glossary cache efficiency is low"
      description: "Cache hit ratio is {{ $value }}"

  - alert: GlossarySystemUnhealthy
    expr: glossary_health_status != 1  # 1 = healthy
    for: 2m
    labels:
      severity: critical
    annotations:
      summary: "Glossary system is unhealthy"
      description: "Health check failing"
```

### Dashboard Widgets

**Grafana dashboard panels**:

1. **Search Volume**: Time series of searches per minute
2. **Response Time**: P50, P95, P99 response times
3. **Cache Performance**: Hit ratio and memory usage
4. **System Health**: Current health status and checks
5. **Error Rate**: Percentage of failed searches
6. **Index Stats**: Term count and last update time

## Runbook Templates

### Template: Performance Investigation

```
INCIDENT: Slow glossary search performance
REPORTED BY:
STARTED:
SEVERITY: P2

TIMELINE:
- HH:MM - Issue reported
- HH:MM - Investigation started
- HH:MM - Root cause identified
- HH:MM - Fix applied
- HH:MM - Issue resolved

INVESTIGATION STEPS:
1. Check health status: `GlossaryIndexer.health_check()`
2. Check performance metrics: `GlossaryIndexer.get_stats()`
3. Review cache efficiency
4. Check system resources
5. Review recent changes

ROOT CAUSE:
[To be filled]

RESOLUTION:
[To be filled]

PREVENTION:
[To be filled]

LESSONS LEARNED:
[To be filled]
```

### Template: Index Corruption

```
INCIDENT: Glossary index corruption
REPORTED BY:
STARTED:
SEVERITY: P1

EMERGENCY RESPONSE:
1. Enable fallback mode
2. Notify stakeholders
3. Begin investigation

RECOVERY STEPS:
1. Backup current state
2. Clear corrupted index
3. Restore from source files
4. Verify data integrity
5. Re-enable normal operation

VERIFICATION:
- [ ] Health check passes
- [ ] Search returns expected results
- [ ] Performance is normal
- [ ] No error logs

POST-INCIDENT:
- [ ] Root cause analysis completed
- [ ] Prevention measures implemented
- [ ] Documentation updated
- [ ] Team debriefing scheduled
```

---

## Conclusion

This operations manual provides comprehensive procedures for maintaining the Prismatic Platform glossary system. Regular execution of these procedures will ensure optimal performance, reliability, and availability.

**Key Takeaways**:
- Daily health checks prevent issues before they impact users
- Weekly maintenance keeps the system optimized
- Monthly reviews ensure long-term capacity and security
- Incident response procedures minimize downtime and impact

**Remember**: When in doubt, check system health first, then investigate step by step. Most issues can be resolved through cache clearing or reindexing.

---

**Document Owner**: Platform Engineering Team
**Last Updated**: February 22, 2026
**Next Review**: March 22, 2026