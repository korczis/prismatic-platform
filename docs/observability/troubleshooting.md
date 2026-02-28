# Observability System Troubleshooting

## Common Issues and Solutions

### Dashboard Issues

#### Dashboard Not Loading

**Symptoms:**

- `/observability` page shows error or blank screen
- JavaScript console shows errors
- Charts not rendering

**Diagnosis:**

```bash
# Check if observability route is working
curl -H "Authorization: Bearer $TOKEN" http://localhost:4000/api/observability/health

# Check LiveView WebSocket connection
# Open browser dev tools → Network → WS tab
```

**Solutions:**

1. **Check Authentication**: Ensure user is logged in and has proper permissions
1. **Verify Route**: Confirm `/observability` route is properly configured
1. **Check Dependencies**: Ensure Chart.js is loaded
1. **Review Logs**: Check Phoenix logs for errors

#### Charts Not Updating

**Symptoms:**

- Dashboard loads but charts show no data
- Real-time updates not working
- Static charts with no animation

**Diagnosis:**

```elixir
# Check if metrics collector is running
Process.whereis(PrismaticWeb.Metrics.Collector)

# Check PubSub subscriptions
Phoenix.PubSub.subscribers(Prismatic.PubSub, "observability_metrics")
```

**Solutions:**

1. **Restart Metrics Collector**: Restart the application
1. **Check WebSocket**: Verify WebSocket connection in browser
1. **Verify Hook Registration**: Ensure `ObservabilityChart` hook is registered
1. **Check Data Flow**: Verify metrics are being collected

#### Slow Dashboard Performance

**Symptoms:**

- Dashboard takes long time to load
- Charts lag behind real-time data
- Browser becomes unresponsive

**Solutions:**

1. **Reduce Update Frequency**: Increase update interval
1. **Limit Data Points**: Reduce time series history length
1. **Optimize Queries**: Check database query performance
1. **Browser Resources**: Close other tabs, check memory usage

### Metrics Collection Issues

#### No Metrics Being Collected

**Symptoms:**

- All metric values show 0 or N/A
- No data in time series charts
- Empty metrics API responses

**Diagnosis:**

```elixir
# Check telemetry handlers
:telemetry.list_handlers([])

# Verify collector state
GenServer.call(PrismaticWeb.Metrics.Collector, :get_all_metrics)

# Check for telemetry events
:telemetry.execute([:test, :event], %{value: 1}, %{})
```

**Solutions:**

1. **Restart Collector**: Restart metrics collector process
1. **Check Event Emission**: Verify telemetry events are being emitted
1. **Review Handler Registration**: Ensure handlers are properly attached
1. **Check Application Startup**: Verify collector starts with application

#### Incorrect Metric Values

**Symptoms:**

- Metrics show unexpected values
- Percentiles seem wrong
- Aggregations don't match expectations

**Diagnosis:**

```elixir
# Check raw metric data
collector_state = :sys.get_state(PrismaticWeb.Metrics.Collector)

# Verify calculation logic
PrismaticWeb.Metrics.Collector.get_latency_metrics()
```

**Solutions:**

1. **Verify Units**: Check if metrics use consistent units (ms, seconds, etc.)
1. **Check Calculations**: Review percentile and average calculations
1. **Validate Input Data**: Ensure input measurements are correct
1. **Review Time Windows**: Verify time range calculations

#### Memory Usage Growing

**Symptoms:**

- Application memory usage increases over time
- Metrics collector using excessive memory
- System becomes slow

**Solutions:**

1. **Check Retention**: Verify metric retention period is reasonable
1. **Monitor Cleanup**: Ensure old data points are being pruned
1. **Reduce History**: Decrease time series history length
1. **Restart Collector**: Restart to clear accumulated data

### Alerting Issues

#### Alerts Not Triggering

**Symptoms:**

- Thresholds violated but no alerts
- Alert rules appear inactive
- No notifications received

**Diagnosis:**

```elixir
# Check alert engine status
Process.whereis(PrismaticWeb.Alerts.Engine)

# List alert rules
PrismaticWeb.Alerts.Engine.list_alert_rules()

# Check active alerts
PrismaticWeb.Alerts.Engine.list_active_alerts()
```

**Solutions:**

1. **Verify Rule Status**: Ensure alert rules are enabled
1. **Check Thresholds**: Verify threshold values are correct
1. **Review Operators**: Confirm comparison operators are appropriate
1. **Check Rate Limiting**: Verify alerts aren't being rate limited

#### Too Many False Positives

**Symptoms:**

- Alerts triggering frequently
- Notifications overwhelming operators
- Alert fatigue setting in

**Solutions:**

1. **Adjust Thresholds**: Increase threshold values
1. **Change Operators**: Use different comparison logic
1. **Add Conditions**: Include additional filtering criteria
1. **Increase Rate Limits**: Reduce notification frequency

#### Alerts Not Resolving

**Symptoms:**

- Alerts remain active after issue resolution
- Manual resolution required frequently
- Alert history shows long resolution times

**Solutions:**

1. **Check Auto-Resolution**: Verify automatic resolution logic
1. **Manual Resolution**: Resolve alerts manually via dashboard
1. **Review Conditions**: Ensure resolution conditions are appropriate
1. **Update Rules**: Modify rules for better auto-resolution

### API Issues

#### API Endpoints Not Responding

**Symptoms:**

- 404 errors on observability endpoints
- Timeout errors
- Authentication failures

**Diagnosis:**

```bash
# Check route configuration
curl -v http://localhost:4000/api/observability/health

# Verify authentication
curl -H "Authorization: Bearer $TOKEN" http://localhost:4000/api/observability/metrics
```

**Solutions:**

1. **Check Routes**: Verify router configuration
1. **Verify Authentication**: Ensure API tokens are valid
1. **Check Permissions**: Verify RBAC permissions
1. **Review Logs**: Check Phoenix request logs

#### Slow API Responses

**Symptoms:**

- API calls take longer than expected
- Timeout errors on large requests
- Dashboard updates lag

**Solutions:**

1. **Optimize Queries**: Review database query performance
1. **Add Caching**: Cache frequently accessed data
1. **Reduce Data Size**: Limit response payload size
1. **Scale Resources**: Increase server resources

#### Prometheus Export Issues

**Symptoms:**

- `/api/observability/metrics/export` returns errors
- Prometheus scraping fails
- Metrics format incorrect

**Solutions:**

1. **Check Format**: Verify Prometheus text format compliance
1. **Review Metrics**: Ensure all metrics have valid values
1. **Check Encoding**: Verify UTF-8 encoding
1. **Test Scraping**: Test with Prometheus directly

### Performance Issues

#### High CPU Usage

**Symptoms:**

- Observability components using excessive CPU
- System becomes slow
- High load averages

**Diagnosis:**

```bash
# Check process CPU usage
top -p $(pgrep beam.smp)

# Monitor telemetry overhead
:observer.start()
```

**Solutions:**

1. **Reduce Collection Frequency**: Increase collection intervals
1. **Optimize Calculations**: Review metric calculation algorithms
1. **Limit Concurrent Operations**: Reduce parallel processing
1. **Scale Horizontally**: Add more application instances

#### High Memory Usage

**Symptoms:**

- Memory usage grows continuously
- Out of memory errors
- Garbage collection pressure

**Solutions:**

1. **Check Retention**: Reduce metric retention period
1. **Monitor Leaks**: Look for memory leaks in collectors
1. **Optimize Data Structures**: Use more efficient storage
1. **Restart Periodically**: Schedule periodic restarts

#### Database Performance

**Symptoms:**

- Slow metric queries
- Database connection timeouts
- High database CPU usage

**Solutions:**

1. **Add Indexes**: Create indexes on frequently queried columns
1. **Optimize Queries**: Review and optimize database queries
1. **Use Connection Pooling**: Ensure proper connection pool configuration
1. **Consider Read Replicas**: Use read replicas for metrics queries

### Integration Issues

#### PubSub Not Working

**Symptoms:**

- Real-time updates not working
- Dashboard not receiving updates
- WebSocket connections failing

**Diagnosis:**

```elixir
# Check PubSub status
Process.whereis(Prismatic.PubSub)

# Test broadcasting
Phoenix.PubSub.broadcast(Prismatic.PubSub, "test", {:test, "message"})
```

**Solutions:**

1. **Restart PubSub**: Restart the PubSub process
1. **Check Network**: Verify network connectivity
1. **Review Configuration**: Check PubSub configuration
1. **Monitor Connections**: Check WebSocket connection status

#### External Service Integration

**Symptoms:**

- Webhook notifications failing
- External monitoring not receiving data
- Integration timeouts

**Solutions:**

1. **Check Connectivity**: Verify network access to external services
1. **Review Authentication**: Ensure API keys/tokens are valid
1. **Check Rate Limits**: Verify external service rate limits
1. **Monitor Logs**: Review integration logs for errors

## Diagnostic Commands

### Health Checks

```bash
# Overall system health
curl http://localhost:4000/api/observability/health

# Component-specific health
curl http://localhost:4000/health

# Database connectivity
curl http://localhost:4000/health/ready
```

### Metrics Inspection

```bash
# All metrics
curl http://localhost:4000/api/observability/metrics

# Prometheus format
curl http://localhost:4000/api/observability/metrics/export

# Performance metrics
curl http://localhost:4000/api/observability/performance?time_range=1h
```

### Alert Management

```bash
# List active alerts
curl http://localhost:4000/api/observability/alerts

# List alert rules
curl http://localhost:4000/api/observability/alerts/rules

# Circuit breaker status
curl http://localhost:4000/api/observability/circuit-breakers
```

### Log Analysis

```bash
# Application logs
tail -f log/dev.log | grep -i observability

# Specific component logs
tail -f log/dev.log | grep -i "metrics\|alert\|telemetry"

# Error logs only
tail -f log/dev.log | grep -i error
```

## Emergency Procedures

### Disable All Alerts

```elixir
# Disable all alert rules
PrismaticWeb.Alerts.Engine.list_alert_rules()
|> Enum.each(fn rule ->
  PrismaticWeb.Alerts.Engine.update_alert_rule(rule.id, %{enabled: false})
end)
```

### Reset Metrics Collector

```elixir
# Restart metrics collector
Supervisor.terminate_child(PrismaticWeb.Supervisor, PrismaticWeb.Metrics.Collector)
Supervisor.restart_child(PrismaticWeb.Supervisor, PrismaticWeb.Metrics.Collector)
```

### Clear Alert History

```elixir
# Resolve all active alerts
PrismaticWeb.Alerts.Engine.list_active_alerts()
|> Enum.each(fn alert ->
  PrismaticWeb.Alerts.Engine.resolve_alert(alert.id, "system", "Emergency resolution")
end)
```

### Bypass Observability

If observability is causing system issues:

1. **Comment out supervisors** in `application.ex`
1. **Disable routes** in `router.ex`
1. **Remove telemetry handlers** temporarily
1. **Restart application**

## Support and Escalation

### Log Collection

When reporting issues, collect:

1. **Application logs** with timestamps
1. **System metrics** (CPU, memory, disk)
1. **Database performance** metrics
1. **Network connectivity** status
1. **Configuration files** (sanitized)

### Performance Profiling

```elixir
# Start profiling
:fprof.start()
:fprof.trace([:start])

# Run problematic operation
PrismaticWeb.Metrics.Collector.get_all_metrics()

# Stop and analyze
:fprof.trace([:stop])
:fprof.profile()
:fprof.analyse()
```

This troubleshooting guide should help resolve most common observability system issues quickly and
effectively.

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
