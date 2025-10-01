# Quick Start: Prometheus Monitoring

**Status**: ✅ Prometheus is now running and successfully scraping metrics!

## What's Running

- **Phoenix Server**: http://localhost:4000
- **Metrics Endpoint**: http://localhost:4000/metrics
- **Prometheus UI**: http://localhost:9090

## Current Status

All systems are operational:

```
✅ Prometheus: Running on port 9090
✅ Metrics Endpoint: Responding with Prometheus format
✅ Scraping: Active (15 second interval)
✅ Targets: 2/2 UP
   - prismatic_storage (localhost:4000): UP
   - prometheus (localhost:9090): UP
```

## Quick Access Links

### Prometheus Web UI

- **Main UI**: http://localhost:9090
- **Targets**: http://localhost:9090/targets
- **Graph**: http://localhost:9090/graph
- **Alerts**: http://localhost:9090/alerts

### Try These Queries

Click "Graph" in Prometheus UI and try:

1. **VM Memory Usage** (bytes):
   ```promql
   prismatic_storage_vm_memory_total
   ```

2. **Process Count**:
   ```promql
   prismatic_storage_vm_process_count
   ```

3. **Adapter Health** (1=healthy, 0=unhealthy):
   ```promql
   prismatic_storage_adapters_adapter_healthy
   ```

4. **Healthy Adapters Count**:
   ```promql
   sum(prismatic_storage_adapters_adapter_healthy)
   ```

5. **Adapter Response Time** (milliseconds):
   ```promql
   prismatic_storage_adapters_adapter_response_time
   ```

6. **95th Percentile Latency**:
   ```promql
   prismatic_storage_adapters_adapter_p95_latency
   ```

7. **Operations Rate** (ops/sec over last 5 minutes):
   ```promql
   rate(prismatic_storage_operations_operations_total[5m])
   ```

8. **Memory Usage by Type**:
   ```promql
   prismatic_storage_vm_memory_processes
   prismatic_storage_vm_memory_binary
   prismatic_storage_vm_memory_ets
   ```

## Current Adapter Status

Based on latest scrape:

```
✅ ets_cache: healthy (response time: 0.2ms)
✅ meilisearch: healthy (response time: 45.1ms)
✅ postgres_db: healthy (response time: 15.3ms)
❌ redis_cache: unhealthy (not connected)
```

## Example Visualizations

### Memory Usage Over Time

1. Go to http://localhost:9090/graph
2. Enter query: `prismatic_storage_vm_memory_total`
3. Click "Graph" tab
4. Set time range: "Last 1 hour"

### Adapter Performance Comparison

1. Enter query: `prismatic_storage_adapters_adapter_response_time`
2. This shows response time for each adapter with labels
3. Switch to "Graph" view to see trends

### System Health Dashboard

Create a quick dashboard by opening multiple browser tabs:

- Tab 1: `prismatic_storage_vm_memory_total` (Memory)
- Tab 2: `prismatic_storage_vm_process_count` (Processes)
- Tab 3: `prismatic_storage_adapters_adapter_healthy` (Adapter Health)
- Tab 4: `rate(prismatic_storage_operations_operations_total[5m])` (Operation Rate)

## Stopping Prometheus

```bash
# Find Prometheus process
ps aux | grep prometheus

# Kill it (replace PID)
kill <PID>

# Or use killall
killall prometheus
```

## Restarting Prometheus

```bash
cd /Users/korczis/dev/prismatic-platform
prometheus --config.file=prometheus.yml --web.listen-address=:9090 --storage.tsdb.path=/tmp/prometheus-data &
```

## Available Metrics Reference

### VM Metrics

| Metric | Type | Description |
|--------|------|-------------|
| `prismatic_storage_vm_memory_total` | gauge | Total memory usage (bytes) |
| `prismatic_storage_vm_memory_processes` | gauge | Memory used by processes (bytes) |
| `prismatic_storage_vm_memory_binary` | gauge | Memory used by binaries (bytes) |
| `prismatic_storage_vm_memory_ets` | gauge | Memory used by ETS tables (bytes) |
| `prismatic_storage_vm_process_count` | gauge | Number of active processes |
| `prismatic_storage_vm_run_queue` | gauge | Length of run queue |
| `prismatic_storage_vm_uptime` | counter | System uptime (milliseconds) |
| `prismatic_storage_vm_scheduler_count` | gauge | Number of schedulers |

### Adapter Metrics (with `adapter` label)

| Metric | Type | Description |
|--------|------|-------------|
| `prismatic_storage_adapters_adapter_healthy` | gauge | Health status (1=healthy, 0=unhealthy) |
| `prismatic_storage_adapters_adapter_response_time` | gauge | Response time (milliseconds) |
| `prismatic_storage_adapters_adapter_operations` | counter | Total operations performed |
| `prismatic_storage_adapters_adapter_error_rate` | gauge | Error rate (0-1) |
| `prismatic_storage_adapters_adapter_p95_latency` | gauge | 95th percentile latency (ms) |
| `prismatic_storage_adapters_adapter_p99_latency` | gauge | 99th percentile latency (ms) |
| `prismatic_storage_adapters_adapter_memory_usage` | gauge | Adapter memory usage (bytes) |
| `prismatic_storage_adapters_adapter_active_connections` | gauge | Number of active connections |

### Operation Metrics

| Metric | Type | Description |
|--------|------|-------------|
| `prismatic_storage_operations_operations_total` | counter | Total operations |
| `prismatic_storage_operations_operations_success` | counter | Successful operations |
| `prismatic_storage_operations_operations_failed` | counter | Failed operations |

### Latency Metrics

| Metric | Type | Description |
|--------|------|-------------|
| `prismatic_storage_latency_latency_p50` | gauge | 50th percentile latency (ms) |
| `prismatic_storage_latency_latency_p95` | gauge | 95th percentile latency (ms) |
| `prismatic_storage_latency_latency_p99` | gauge | 99th percentile latency (ms) |
| `prismatic_storage_latency_latency_max` | gauge | Maximum latency (ms) |
| `prismatic_storage_latency_latency_avg` | gauge | Average latency (ms) |

### Health Metrics

| Metric | Type | Description |
|--------|------|-------------|
| `prismatic_storage_health_health_total_adapters` | gauge | Total number of adapters |
| `prismatic_storage_health_health_healthy_adapters` | gauge | Number of healthy adapters |
| `prismatic_storage_health_health_unhealthy_adapters` | gauge | Number of unhealthy adapters |

## Advanced PromQL Examples

### Calculate Error Percentage

```promql
100 * (
  sum(prismatic_storage_operations_operations_failed)
  /
  sum(prismatic_storage_operations_operations_total)
)
```

### Memory Usage Percentage

```promql
100 * (
  prismatic_storage_vm_memory_processes
  /
  prismatic_storage_vm_memory_total
)
```

### Adapter Availability

```promql
100 * (
  sum(prismatic_storage_adapters_adapter_healthy)
  /
  count(prismatic_storage_adapters_adapter_healthy)
)
```

### Operation Success Rate (last 5 minutes)

```promql
100 * (
  rate(prismatic_storage_operations_operations_success[5m])
  /
  rate(prismatic_storage_operations_operations_total[5m])
)
```

## Next Steps

1. **Grafana Setup** (Phase 6):
   - Install Grafana
   - Add Prometheus data source
   - Import pre-built dashboards

2. **Alerting** (Phase 6):
   - Define alert rules
   - Configure notification channels
   - Set up on-call rotations

3. **Long-term Storage**:
   - Configure Prometheus retention
   - Set up remote write (optional)
   - Plan for metric aggregation

## Troubleshooting

### Metrics endpoint returns 500 error

This was fixed - the PrometheusExporter now handles different health report formats correctly.

### Target shows as DOWN

- Check Phoenix server is running: `curl http://localhost:4000/health`
- Check metrics endpoint: `curl http://localhost:4000/metrics`
- Verify Prometheus config: `cat prometheus.yml`

### No data in queries

- Wait 15-30 seconds for first scrape
- Check targets page: http://localhost:9090/targets
- Verify metric name is correct (case-sensitive)

## Resources

- **Prometheus Query Basics**: https://prometheus.io/docs/prometheus/latest/querying/basics/
- **PromQL Examples**: https://prometheus.io/docs/prometheus/latest/querying/examples/
- **Grafana Integration**: Coming in Phase 6

---

**Monitoring Status**: ✅ FULLY OPERATIONAL

**Phase 5**: Complete - Property-based testing & Prometheus export
**Phase 6**: Coming soon - Grafana dashboards & Alert rules
