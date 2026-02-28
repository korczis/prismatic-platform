# Vision Processing Deployment Runbook

## Table of Contents
1. [Pre-Deployment Checklist](#pre-deployment-checklist)
2. [Canary Deployment Procedure](#canary-deployment-procedure)
3. [Monitoring & Alerts](#monitoring--alerts)
4. [Emergency Rollback](#emergency-rollback)
5. [Troubleshooting](#troubleshooting)
6. [Post-Deployment Validation](#post-deployment-validation)

## Pre-Deployment Checklist

### Infrastructure Requirements
- [ ] Docker images built with libvips support
- [ ] Staging environment tested successfully
- [ ] Database migrations completed
- [ ] Feature flags configured at 0%
- [ ] Monitoring dashboards ready
- [ ] Alert channels configured (PagerDuty, Slack)
- [ ] Rollback procedure documented and tested

### Code Verification
```bash
# Run full test suite
mix test

# Check for compilation warnings
mix compile --warnings-as-errors

# Verify Docker build
docker build -t sparkline:latest .
docker run --rm sparkline:latest bin/sparkline eval "Sparkline.HealthCheck.healthy?()"
```

### Team Communication
- [ ] Deployment window scheduled
- [ ] On-call engineer assigned
- [ ] Stakeholders notified
- [ ] Rollback authority confirmed

## Canary Deployment Procedure

### Stage 1: Initial Rollout (5%)
```elixir
# Enable for 5% of traffic
Sparkline.FeatureFlags.set_rollout(:vision_processing, 5)
Sparkline.FeatureFlags.set_rollout(:image_preflight, 5)
```

**Monitor for 30 minutes:**
- Error rate < 1%
- P95 latency < 2 seconds
- Memory usage stable
- No critical alerts

### Stage 2: Expand Rollout (25%)
```elixir
# Increase to 25% if metrics are good
Sparkline.FeatureFlags.set_rollout(:vision_processing, 25)
Sparkline.FeatureFlags.set_rollout(:image_preflight, 25)
```

**Monitor for 1 hour:**
- Error rate < 1%
- P99 latency < 3 seconds
- CPU usage < 80%
- Vision processing success rate > 95%

### Stage 3: Half Rollout (50%)
```elixir
# Increase to 50%
Sparkline.FeatureFlags.set_rollout(:vision_processing, 50)
Sparkline.FeatureFlags.set_rollout(:image_preflight, 50)
```

**Monitor for 2 hours:**
- All metrics within SLA
- No memory leaks detected
- Database connection pool healthy
- Customer complaints < baseline

### Stage 4: Full Deployment (100%)
```elixir
# Complete rollout
Sparkline.FeatureFlags.set_rollout(:vision_processing, 100)
Sparkline.FeatureFlags.set_rollout(:image_preflight, 100)
```

**Monitor for 24 hours:**
- Full system stability
- Performance metrics meeting SLA
- Cost analysis within budget

## Monitoring & Alerts

### Key Metrics to Watch

#### Error Rates
```elixir
# Check current error rate
metrics = Sparkline.Telemetry.VisionReporter.get_metrics()
IO.puts("Error rate: #{metrics.error_rate * 100}%")

# Alert thresholds:
# - Warning: > 5% error rate
# - Critical: > 20% error rate
# - Page: > 50% error rate
```

#### Performance Metrics
```elixir
# Check processing times
metrics = Sparkline.Telemetry.VisionReporter.get_metrics()
IO.inspect(%{
  avg_time: metrics.avg_processing_time,
  p95_time: metrics.p95_processing_time,
  p99_time: metrics.p99_processing_time
})

# Alert thresholds:
# - Warning: P95 > 3s
# - Critical: P95 > 5s
# - Page: P95 > 10s
```

#### Resource Usage
```bash
# Monitor container resources
docker stats sparkline

# Check application memory
docker exec sparkline bin/sparkline eval ":erlang.memory(:total) / 1_048_576"

# Alert thresholds:
# - Warning: Memory > 1.5GB
# - Critical: Memory > 2GB
# - Page: OOM errors detected
```

### Dashboard Queries

#### Grafana/Datadog Queries
```sql
-- Error rate over time
SELECT
  time_bucket('1 minute', timestamp) as time,
  COUNT(*) FILTER (WHERE status = 'error') / COUNT(*)::float as error_rate
FROM vision_requests
WHERE timestamp > NOW() - INTERVAL '1 hour'
GROUP BY time
ORDER BY time;

-- Processing time percentiles
SELECT
  percentile_cont(0.50) WITHIN GROUP (ORDER BY duration_ms) as p50,
  percentile_cont(0.95) WITHIN GROUP (ORDER BY duration_ms) as p95,
  percentile_cont(0.99) WITHIN GROUP (ORDER BY duration_ms) as p99
FROM vision_requests
WHERE timestamp > NOW() - INTERVAL '1 hour';
```

## Emergency Rollback

### Automatic Rollback Triggers
The system will automatically rollback if:
- Error rate > 50% for 10+ requests
- Preflight failure rate > 75% for 10+ validations
- Multiple OOM errors detected
- Critical service dependencies fail

### Manual Rollback Procedure

#### Quick Rollback (<30 seconds)
```elixir
# EMERGENCY: Disable all vision features immediately
Sparkline.FeatureFlags.emergency_disable_all()
```

#### Full Rollback (<5 minutes)
```elixir
# Execute comprehensive rollback
{:ok, plan} = Sparkline.Deployment.Rollback.execute("Manual rollback initiated")

# Verify rollback completed
Sparkline.Deployment.Rollback.verify_rollforward_safety()
```

#### Canary Rollback (Partial)
```elixir
# Roll back to previous canary stage
Sparkline.Deployment.Rollback.canary_rollback(25)  # Back to 25%
Sparkline.Deployment.Rollback.canary_rollback(5)   # Back to 5%
Sparkline.Deployment.Rollback.canary_rollback(0)   # Fully disabled
```

### Post-Rollback Actions
1. **Notify team** via Slack/PagerDuty
2. **Preserve logs** for investigation
3. **Document incident** in post-mortem template
4. **Schedule root cause analysis**
5. **Update rollback procedures** if needed

## Troubleshooting

### Common Issues and Solutions

#### High Memory Usage
```elixir
# Check for memory leaks
:erlang.memory()
Process.list() |> Enum.map(&Process.info(&1, :memory)) |> Enum.sort() |> Enum.take(-10)

# Force garbage collection
:erlang.garbage_collect()

# Restart vision reporter if needed
Supervisor.restart_child(Sparkline.Supervisor, Sparkline.Telemetry.VisionReporter)
```

#### Image Processing Failures
```elixir
# Check Vix library status
Code.ensure_loaded?(Vix)
Vix.Vips.Operation.list() |> length()  # Should return 300+ operations

# Test basic image operation
{:ok, img} = Vix.Vips.Image.new_from_file("test.jpg")
Vix.Vips.Image.width(img)

# Check libvips installation
System.cmd("vips", ["--version"])
```

#### Feature Flag Issues
```elixir
# Manually check feature flags
Sparkline.FeatureFlags.get_all()

# Test flag evaluation for specific user
Sparkline.FeatureFlags.enabled?(:vision_processing, user_id: "test_user")

# Reset feature flags to known state
Sparkline.FeatureFlags.update(:vision_processing, enabled: false, rollout_percentage: 0)
Sparkline.FeatureFlags.update(:anthropic_vision, enabled: true, rollout_percentage: 100)
```

#### Database Connection Issues
```elixir
# Check connection pool
Ecto.Adapters.SQL.query!(Sparkline.Repo, "SELECT 1", [])

# Check pool status
:ets.tab2list(:ets.whereis(:telemetry_handler_table))
|> Enum.filter(&match?({[:sparkline, :repo, :query], _, _}, &1))
```

### Debug Commands

```elixir
# Enable debug logging
Logger.configure(level: :debug)

# Check system health
Sparkline.HealthCheck.detailed_status()

# Get vision processing metrics
Sparkline.Telemetry.VisionReporter.get_metrics()

# Check current feature flag status
Sparkline.FeatureFlags.get_all()

# Test image preflight validation
input = %Sparkline.Analysis.Input{
  image_url: "https://example.com/test.jpg",
  traits: ["brand_safety"]
}
Sparkline.Image.Preflight.validate(input)
```

## Post-Deployment Validation

### Smoke Tests
```bash
# Test health endpoint
curl -f http://localhost:4000/health

# Test vision API with feature flag
curl -X POST http://localhost:4000/api/v1/sparkline/analyze \
  -H "Content-Type: application/json" \
  -H "Authorization: Bearer $API_KEY" \
  -d '{"image_url": "https://example.com/test.jpg", "traits": ["brand_safety"]}'
```

### Performance Validation
```elixir
# Run load test (gradually increase load)
for concurrent <- [1, 5, 10, 20, 50] do
  tasks = for _ <- 1..concurrent do
    Task.async(fn ->
      # Simulate vision request
      start = System.monotonic_time()
      # Your vision processing call here
      duration = System.monotonic_time() - start
      System.convert_time_unit(duration, :native, :millisecond)
    end)
  end

  results = Task.await_many(tasks, 30_000)
  avg = Enum.sum(results) / length(results)
  IO.puts("Concurrent: #{concurrent}, Avg time: #{avg}ms")
end
```

### Success Criteria
- [ ] All health checks passing
- [ ] Error rate < 1%
- [ ] P95 latency < 2 seconds
- [ ] Memory usage stable over 24 hours
- [ ] No critical alerts in 24 hours
- [ ] Customer satisfaction metrics stable

## Rollforward After Rollback

Before re-attempting deployment after a rollback:

1. **Root Cause Analysis**
   - Review error logs
   - Analyze metrics at failure point
   - Identify code or infrastructure issues

2. **Fix Verification**
   ```bash
   # Run comprehensive test suite
   mix test --cover

   # Run integration tests
   mix test --only integration

   # Test in staging environment
   MIX_ENV=staging mix phx.server
   ```

3. **Safety Check**
   ```elixir
   # Verify system is stable for rollforward
   {:ok, checks} = Sparkline.Deployment.Rollback.verify_rollforward_safety()
   IO.inspect(checks)
   ```

4. **Gradual Re-deployment**
   - Start with 1% instead of 5%
   - Double monitoring duration at each stage
   - Have team on standby

## Contact Information

### Escalation Path
1. **On-Call Engineer**: Check PagerDuty schedule
2. **Team Lead**: Slack #sparkline-emergency
3. **Platform Team**: Slack #platform-ops
4. **Executive**: Only for customer-impacting P0 incidents

### Resources
- [Architecture Documentation](./VISION_ARCHITECTURE.md)
- [API Documentation](./API.md)
- [Performance Benchmarks](./BENCHMARKS.md)
- [Incident Response Playbook](./INCIDENT_RESPONSE.md)

---

*Last Updated: January 2024*
*Version: 1.0.0 - Production Ready with Vix Integration*

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
