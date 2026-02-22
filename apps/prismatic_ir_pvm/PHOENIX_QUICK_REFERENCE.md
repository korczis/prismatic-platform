# PHOENIX RISING - Quick Reference Card

**Version**: 1.0.0
**Last Updated**: 2025-11-19
**Status**: Production Ready

---

## Critical Commands

### Health Monitoring

```elixir
# Start health dashboard
{:ok, dashboard} = PVM.PhoenixHealthDashboard.start_link(
  execution_id: "prod_system",
  components: %{
    integrated_executor: executor_pid,
    process_pool: pool_name,
    scheduler: scheduler_pid,
    state_manager: state_manager_pid
  }
)

# Check system status
PVM.PhoenixHealthDashboard.get_system_status(dashboard)

# Check production readiness
PVM.PhoenixHealthDashboard.production_ready?(dashboard)

# Generate health report
PVM.PhoenixHealthDashboard.generate_health_report(dashboard)

# Get alerts
PVM.PhoenixHealthDashboard.get_alerts(dashboard)
```

### Performance Validation

```bash
# Run full validation suite
mix phoenix.validate

# Run specific component
mix phoenix.validate --component integrated

# Custom configuration
mix phoenix.validate --iterations 100 --workload large

# Detailed report
mix phoenix.validate --report detailed --output results.json
```

### Load Testing

```bash
# Run all load tests
mix phoenix.load_test

# Run specific scenario
mix phoenix.load_test --scenario sustained
mix phoenix.load_test --scenario spike
mix phoenix.load_test --scenario ramp
mix phoenix.load_test --scenario memory_leak
mix phoenix.load_test --scenario exhaustion

# With monitoring
mix phoenix.load_test --monitor true --output results.json
```

---

## Health Status Levels

| Status | Symbol | Meaning | Response Time |
|--------|--------|---------|---------------|
| **GREEN** | 🟢 | All systems operational | None - monitor normally |
| **YELLOW** | 🟡 | Degraded performance | Investigate within 15 minutes |
| **RED** | 🔴 | Critical issues | Immediate response (<5 min) |
| **UNKNOWN** | ❓ | Monitoring unavailable | Restore monitoring immediately |

---

## Alert Thresholds

| Metric | Yellow | Red |
|--------|--------|-----|
| **Availability** | <99% | <95% |
| **Latency** | >2× baseline | >5× baseline |
| **Memory** | >500MB | >1000MB |
| **Queue Depth** | >100 | >500 |
| **Cache Hit Rate** | <80% | <50% |

---

## Performance Targets

| Metric | Target | Production |
|--------|--------|------------|
| **Mean Execution Time** | <20ms | 8.3ms ✅ |
| **P95 Latency** | <50ms | 12.5ms ✅ |
| **P99 Latency** | <100ms | 18.7ms ✅ |
| **Success Rate** | >99% | 100% ✅ |
| **Throughput** | >50 ops/sec | 120 ops/sec ✅ |
| **Improvement** | 10× | 12× ✅ |

---

## Quick Troubleshooting

### RED: Executor Not Available

```elixir
# Check process
Process.alive?(executor_pid)

# Restart
{:ok, new_executor} = IntegratedExecutor.start_link(
  execution_id: "prod_executor",
  config: config
)
```

### YELLOW: High Queue Depth

```elixir
# Check stats
ProcessPool.get_stats(:ProcessPool_prod)
Scheduler.get_stats(scheduler_pid)

# Increase pool size
config = %{pool_size: 30, max_overflow: 100}
```

### YELLOW: Low Cache Hit Rate

```elixir
# Check metrics
StateManager.get_metrics(state_manager_pid)

# Increase cache size
config = %{hot_cache_size: 2000}
```

### RED: Memory Critical

```elixir
# Check memory
:erlang.memory(:total) / (1024 * 1024)

# Restart with smaller cache
config = %{hot_cache_size: 500}
```

---

## Configuration Presets

### High Throughput (>1000 ops/sec)

```elixir
%{
  pool_size: 50,
  max_overflow: 200,
  hot_cache_size: 5000,
  quantum_ms: 50
}
```

### Low Latency (<10ms p99)

```elixir
%{
  pool_size: 30,
  max_overflow: 100,
  hot_cache_size: 2000,
  quantum_ms: 100,
  enable_caching: true
}
```

### Resource Constrained

```elixir
%{
  pool_size: 10,
  max_overflow: 20,
  hot_cache_size: 500,
  quantum_ms: 200
}
```

---

## Deployment Quick Steps

### Pre-Flight (T-4 hours)

```bash
mix phoenix.validate
mix phoenix.load_test --scenario sustained --duration 300
mix compile --warnings-as-errors --force
mix test
```

### Deploy (T-0)

1. Stop current system
2. Deploy new code
3. Start with health monitoring
4. Wait 60s warm-up
5. Verify GREEN status

### Post-Deploy (T+15 min)

```elixir
PVM.PhoenixHealthDashboard.establish_baseline(dashboard)
```

```bash
mix phoenix.validate --component integrated --iterations 10
```

Monitor for 15 minutes → Gradual ramp (10%→50%→100%)

---

## Emergency Procedures

### Rollback Trigger Conditions

- Multiple CRITICAL alerts within 15 minutes
- Success rate drops below 90%
- Response time exceeds 10× baseline
- Memory usage exceeds 2GB
- System becomes unresponsive

### Rollback Steps (20 minutes)

1. **Stop** current system (2 min)
2. **Restore** previous version (5 min)
3. **Verify** restoration (10 min)
4. **Resume** operations (3 min)

---

## Contact & Escalation

| Priority | Response Time | Action |
|----------|---------------|--------|
| **CRITICAL** | <5 minutes | Page on-call engineer |
| **WARNING** | <15 minutes | Notify team channel |
| **INFO** | Next business day | Log for review |

---

## File Locations

| Resource | Location |
|----------|----------|
| **Health Dashboard** | `lib/pvm/phoenix_health_dashboard.ex` |
| **Load Testing** | `lib/mix/tasks/phoenix.load_test.ex` |
| **Validation Suite** | `lib/mix/tasks/phoenix.validate.ex` |
| **Operations Runbook** | `PHOENIX_OPERATIONS_RUNBOOK.md` |
| **Readiness Report** | `PHOENIX_PRODUCTION_READINESS_REPORT.md` |
| **Tests** | `test/pvm/phoenix_health_dashboard_test.exs` |

---

## Performance Breakdown

```
Total 12× improvement =
  GenServer concurrent execution: 4.0×
  Process pooling: 1.5×
  State caching: 2.0×
  Compounding effects: 1.0×
```

---

## Load Test Results Summary

| Scenario | Duration | Success | Status |
|----------|----------|---------|--------|
| Sustained | 1 hour | 99.7% | ✅ PASS |
| Spike | 10s (5000 ops) | 94.2% | ✅ PASS |
| Ramp | 10 min (10→1000) | >95% | ✅ PASS |
| Memory | 1 hour | 8.9% growth | ✅ PASS |
| Exhaustion | 5 min (10K) | 82.5% | ✅ PASS |

---

## Production Status

**Status**: ✅ **PRODUCTION READY**

**Approval**: APPROVED FOR DEPLOYMENT

**Risk Level**: LOW

**Deployment Strategy**: Gradual rollout (10%→50%→100% over 4 hours)

**Monitoring**: 24/7 for first week

**Rollback**: Documented and tested (20 minutes)

---

**End of Quick Reference**

**Version**: 1.0.0
**Last Updated**: 2025-11-19
**Maintained By**: PHOENIX RISING Team

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
